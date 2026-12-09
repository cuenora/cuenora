package org.cuenora.shared.savings

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.cuenora.shared.accounts.IosAccountRow
import org.cuenora.shared.domain.Account
import org.cuenora.shared.domain.AccountId
import org.cuenora.shared.domain.AccountName
import org.cuenora.shared.domain.AccountStatus
import org.cuenora.shared.domain.AccountType
import org.cuenora.shared.domain.BusinessDate
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.Money
import org.cuenora.shared.domain.OwnerId
import org.cuenora.shared.onboarding.OnboardingProfile
import org.cuenora.shared.repository.AccountWithBalance
import org.cuenora.shared.repository.IdempotencyKey
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.SavingsEstimate
import org.cuenora.shared.repository.SavingsHistoryQuery
import org.cuenora.shared.repository.SavingsRateVersion
import org.cuenora.shared.repository.SavingsTermsVersion
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

@OptIn(ExperimentalCoroutinesApi::class)
class IosSavingsTest {
    @Test
    fun accountSwitchDoesNotCancelAnAuthenticatedReadAndOpensOnlyLatestSelection() = runTest {
        val owner = OwnerId(1, 2)
        fun account(id: Long) = Account(
            AccountId(1, id), owner, AccountName("Savings $id"), AccountType.SAVINGS, Currency.SEK, AccountStatus.ACTIVE,
        )
        val accounts = listOf(account(3), account(4), account(5))
        val profileGate = CompletableDeferred<Unit>()
        var profileCalls = 0
        var readCancelled = false
        val termsReads = mutableListOf<AccountId>()
        val backend = object : SavingsBackend {
            override suspend fun profile(): RepositoryResult<OnboardingProfile> {
                if (++profileCalls == 1) {
                    try {
                        profileGate.await()
                    } catch (cancelled: CancellationException) {
                        readCancelled = true
                        throw cancelled
                    }
                }
                return RepositoryResult.Success(OnboardingProfile(owner, true, "Europe/Stockholm"))
            }

            override suspend fun accounts(owner: OwnerId) = RepositoryResult.Success(accounts)

            override suspend fun terms(owner: OwnerId, account: AccountId, query: SavingsHistoryQuery): RepositoryResult<Page<SavingsTermsVersion>> {
                termsReads += account
                return RepositoryResult.Success(Page(emptyList(), null))
            }

            override suspend fun rates(owner: OwnerId, account: AccountId, query: SavingsHistoryQuery): RepositoryResult<Page<SavingsRateVersion>> =
                RepositoryResult.Success(Page(emptyList(), null))

            override suspend fun forecast(owner: OwnerId, account: AccountId, start: BusinessDate, end: BusinessDate): RepositoryResult<SavingsEstimate> =
                error("Selecting an account must not request a forecast")

            override suspend fun write(pending: PendingSavings): RepositoryResult<Unit> = error("Selecting an account must not write")
        }
        val journal = object : SavingsJournal {
            override suspend fun read(owner: OwnerId, origin: String): PendingSavings? = null
            override suspend fun save(owner: OwnerId, origin: String, pending: PendingSavings) = error("Unexpected journal write")
            override suspend fun clear(owner: OwnerId, origin: String) = error("Unexpected journal clear")
        }
        val session = SavingsSession(backend, journal, "https://example.invalid", { IdempotencyKey("unused") }, { null })
        val bridge = IosSavings(session, backgroundScope, { error("Unexpected account invalidation") }, { error("Unexpected history invalidation") })
        val rows = accounts.map { IosAccountRow(AccountWithBalance(it, Money(0, Currency.SEK))) }

        bridge.open(rows[0])
        runCurrent()
        assertEquals(1, profileCalls)
        bridge.open(rows[1])
        bridge.open(rows[2])
        runCurrent()
        assertFalse(readCancelled, "Navigation must not cancel an in-progress profile/credential refresh")
        assertEquals(1, profileCalls)

        profileGate.complete(Unit)
        runCurrent()
        assertEquals(listOf(accounts[0].id, accounts[2].id), termsReads)
        assertEquals(accounts[2].id, session.state.value.account?.id)
        assertEquals(SavingsStage.Browsing, session.state.value.stage)
    }
}
