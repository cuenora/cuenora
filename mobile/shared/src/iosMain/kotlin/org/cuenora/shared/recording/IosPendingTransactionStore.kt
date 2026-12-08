@file:OptIn(kotlinx.cinterop.ExperimentalForeignApi::class, kotlinx.cinterop.BetaInteropApi::class)

package org.cuenora.shared.recording

import kotlinx.cinterop.addressOf
import kotlinx.cinterop.usePinned
import kotlinx.coroutines.CancellationException
import org.cuenora.shared.domain.OwnerId
import org.cuenora.shared.repository.TransactionCreateCommand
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

private const val PENDING_TRANSACTION_SERVICE = "org.cuenora.pending-transaction.v1"
private const val MAX_RECORD_BYTES = 16_384

/** Device-only write-ahead record. A different unresolved operation cannot replace it. */
internal class IosPendingTransactionStore(origin: String) : PendingTransactionStore {
    private val namespace = sessionNamespace(origin)
    // Each signed-in lifetime gets its own expected record. All access uses sessionOperation.
    private var expected: PendingTransaction? = null

    override suspend fun read(owner: OwnerId): PendingTransaction? = storage {
        readRecord(owner).also { expected = it }
    }

    override suspend fun save(pending: PendingTransaction) = storage {
        require(pending.command is TransactionCreateCommand.Income || pending.command is TransactionCreateCommand.Expense)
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

    override suspend fun clear(owner: OwnerId) = storage {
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

    private fun readRecord(owner: OwnerId): PendingTransaction? {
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
            PendingTransaction.decode(bytes.decodeToString(throwOnInvalidSequence = true)).also {
                require(it.owner == owner)
                require(it.command is TransactionCreateCommand.Income || it.command is TransactionCreateCommand.Expense)
            }
        } finally {
            CFRelease(result)
        }
    }

    private fun query(owner: OwnerId, vararg extras: Pair<CFStringRef?, Any?>) = keychainDictionary(
        kSecClass to keychainString(kSecClassGenericPassword),
        kSecAttrService to PENDING_TRANSACTION_SERVICE,
        kSecAttrAccount to "$namespace|${owner.highBits}|${owner.lowBits}",
        kSecAttrSynchronizable to false,
        *extras,
    )

    private suspend fun <T> storage(block: () -> T): T = try {
        sessionOperation(block)
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        throw PendingTransactionStoreException()
    }
}
