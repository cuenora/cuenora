@file:OptIn(kotlinx.cinterop.ExperimentalForeignApi::class, kotlinx.cinterop.BetaInteropApi::class)

package org.cuenora.shared.recurrence

import kotlinx.cinterop.addressOf
import kotlinx.cinterop.usePinned
import kotlinx.coroutines.CancellationException
import org.cuenora.shared.domain.OwnerId
import org.cuenora.shared.session.copyKeychainResult
import org.cuenora.shared.session.keychainDictionary
import org.cuenora.shared.session.keychainString
import org.cuenora.shared.session.sessionNamespace
import org.cuenora.shared.session.sessionOperation
import org.cuenora.shared.session.withCFDictionary
import platform.CoreFoundation.CFDataGetBytePtr
import platform.CoreFoundation.CFDataGetLength
import platform.CoreFoundation.CFDataRef
import platform.CoreFoundation.CFGetTypeID
import platform.CoreFoundation.CFDataGetTypeID
import platform.CoreFoundation.CFRelease
import platform.CoreFoundation.CFStringRef
import platform.Foundation.NSData
import platform.Foundation.create
import platform.Security.*
import platform.posix.memcpy

private const val PENDING_RECURRENCE_SERVICE = "org.cuenora.pending-recurrence.v1"
private const val MAX_RECORD_BYTES = 16_384

/** Device-only write-ahead record. A different unresolved operation cannot replace it. */
internal class IosRecurrenceJournal(private val origin: String) : RecurrenceJournal {
    private val namespace = sessionNamespace(origin)
    // Reconcile only the command observed by this signed-in lifetime.
    private var expected: PendingRecurrence? = null

    override suspend fun read(owner: OwnerId, origin: String): PendingRecurrence? = storage {
        require(origin == this.origin)
        readRecord(owner).also { expected = it }
    }

    override suspend fun save(owner: OwnerId, origin: String, pending: PendingRecurrence) = storage {
        require(origin == this.origin && pending.origin == origin && pending.owner == owner)
        val record = pending.encode()
        val bytes = record.encodeToByteArray()
        require(bytes.size in 1..MAX_RECORD_BYTES)
        val data = bytes.usePinned { NSData.create(bytes = it.addressOf(0), length = bytes.size.toULong()) }
        val status = withCFDictionary(query(pending.owner,
            kSecValueData to data,
            kSecAttrAccessible to keychainString(kSecAttrAccessibleWhenUnlockedThisDeviceOnly),
        )) { SecItemAdd(it, null) }

        require(status == errSecSuccess || status == errSecDuplicateItem)
        // No SecItemUpdate: an existing item must contain exactly this command and key.
        require(readRecord(pending.owner)?.encode() == record)
        expected = pending
    }

    override suspend fun clear(owner: OwnerId, origin: String) = storage {
        require(origin == this.origin)
        val acknowledged = requireNotNull(expected)
        require(acknowledged.owner == owner)
        val current = readRecord(owner)
        if (current != null) {
            // A delayed acknowledgement must not delete another lifetime's newer operation.
            require(current.encode() == acknowledged.encode())
            val status = withCFDictionary(query(owner)) { SecItemDelete(it) }
            require(status == errSecSuccess || status == errSecItemNotFound)
        }
        expected = null
    }

    private fun readRecord(owner: OwnerId): PendingRecurrence? {
        val result = copyKeychainResult(query(owner,
            kSecReturnData to true,
            kSecMatchLimit to keychainString(kSecMatchLimitOne),
        )) ?: return null

        return try {
            require(CFGetTypeID(result) == CFDataGetTypeID())
            val data = result as CFDataRef
            val length = CFDataGetLength(data)
            require(length in 1..MAX_RECORD_BYTES.toLong())
            val source = requireNotNull(CFDataGetBytePtr(data))
            val bytes = ByteArray(length.toInt())
            bytes.usePinned { memcpy(it.addressOf(0), source, length.toULong()) }
            PendingRecurrence.decode(bytes.decodeToString(throwOnInvalidSequence = true)).also {
                require(it.owner == owner && it.origin == origin)
            }
        } finally {
            CFRelease(result)
        }
    }

    private fun query(owner: OwnerId, vararg extras: Pair<CFStringRef?, Any?>) = keychainDictionary(
        kSecClass to keychainString(kSecClassGenericPassword),
        kSecAttrService to PENDING_RECURRENCE_SERVICE,
        kSecAttrAccount to "$namespace|${owner.highBits}|${owner.lowBits}",
        kSecAttrSynchronizable to false,
        *extras,
    )

    private suspend fun <T> storage(block: () -> T): T = try {
        sessionOperation(block)
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        throw RecurrenceJournalException()
    }
}
