@file:OptIn(kotlinx.cinterop.ExperimentalForeignApi::class, kotlinx.cinterop.BetaInteropApi::class)

package org.cuenora.shared.onboarding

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

private const val PENDING_ACCOUNT_SERVICE = "org.cuenora.pending-account.v1"
private const val MAX_RECORD_BYTES = 16_384

/** Device-only write-ahead record. A different unresolved operation cannot replace it. */
internal class IosPendingAccountStore(origin: String) : PendingAccountStore {
    private val namespace = sessionNamespace(origin)

    override suspend fun read(owner: OwnerId): PendingAccount? = storage { readRecord(owner) }

    override suspend fun save(pending: PendingAccount) = storage {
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
    }

    override suspend fun clear(owner: OwnerId) = storage {
        val status = withCFDictionary(query(owner)) { SecItemDelete(it) }
        require(status == errSecSuccess || status == errSecItemNotFound)
    }

    private fun readRecord(owner: OwnerId): PendingAccount? {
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
            PendingAccount.decode(bytes.decodeToString(throwOnInvalidSequence = true)).also {
                require(it.owner == owner)
            }
        } finally {
            CFRelease(result)
        }
    }

    private fun query(owner: OwnerId, vararg extras: Pair<CFStringRef?, Any?>) = keychainDictionary(
        kSecClass to keychainString(kSecClassGenericPassword),
        kSecAttrService to PENDING_ACCOUNT_SERVICE,
        kSecAttrAccount to "$namespace|${owner.highBits}|${owner.lowBits}",
        kSecAttrSynchronizable to false,
        *extras,
    )

    private suspend fun <T> storage(block: () -> T): T = try {
        sessionOperation(block)
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        throw PendingAccountStoreException()
    }
}
