/*
 * Focused port of libraries/accountselect (Element X Android v26.11.0, PR #7967):
 * PermalinkDataPillText, AccountSelectEvent, AccountSelectState, AccountSelectPresenter.
 */
package io.element.android.libraries.accountselect

import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.PermalinkData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.toMatrixUser
import io.element.android.libraries.matrix.ui.OtherAccount

private const val BUBBLE_ICON = "💬"

fun PermalinkData.toPillText(): String? = when (this) {
    is PermalinkData.RoomLink -> {
        if (eventId != null || threadId != null) {
            "$BUBBLE_ICON > ${roomIdOrAlias.identifier}"
        } else {
            roomIdOrAlias.identifier
        }
    }
    is PermalinkData.UserLink -> userId.value
    is PermalinkData.FallbackLink,
    is PermalinkData.RoomEmailInviteLink -> null
}

sealed interface AccountSelectEvent {
    data object ToggleAccountListExpanded : AccountSelectEvent
    data class SelectAccount(val sessionId: SessionId) : AccountSelectEvent
}

data class AccountSelectState(
    val linkPillText: String?,
    val isRoomLink: Boolean,
    val currentAccount: MatrixUser?,
    val otherAccounts: List<OtherAccount>,
    val isAccountListExpanded: Boolean,
    val switchError: String? = null,
)

class AccountSelectPresenter(
    private val permalinkData: PermalinkData,
    sessionStore: SessionStore,
    private val matrixClientProvider: MatrixClientProvider,
) {
    private val linkPillText = permalinkData.toPillText()
    private val isRoomLink = permalinkData is PermalinkData.RoomLink
    private var currentSessionId: SessionId? = sessionStore.getLatestSession()?.userId?.let(::SessionId)
    private var isAccountListExpanded: Boolean = true
    private var switchError: String? = null
    private val baseUsers: List<MatrixUser> = sessionStore.getAllSessions().map { it.toMatrixUser() }
    private val observedClients = mutableSetOf<SessionId>()

    var state: AccountSelectState = computeState()
        private set

    init {
        baseUsers.forEach { user ->
            val client = matrixClientProvider.getOrNull(user.userId)
            if (client != null && observedClients.add(user.userId)) {
                client.addProfileListener { refresh() }
            }
        }
    }

    fun refresh() {
        state = computeState()
    }

    fun handleEvent(event: AccountSelectEvent) {
        when (event) {
            AccountSelectEvent.ToggleAccountListExpanded -> {
                isAccountListExpanded = !isAccountListExpanded
            }
            is AccountSelectEvent.SelectAccount -> {
                currentSessionId = event.sessionId
                switchError = null
            }
        }
        refresh()
    }

    fun setSwitchError(error: String?) {
        switchError = error
        refresh()
    }

    private fun computeState(): AccountSelectState {
        val accounts = baseUsers.map { baseUser ->
            val client = matrixClientProvider.getOrNull(baseUser.userId)
            if (client == null) {
                baseUser
            } else {
                val profile = client.userProfile
                baseUser.copy(
                    displayedStatus = profile.displayedStatus,
                    rawStatus = profile.rawStatus,
                )
            }
        }
        val currentAccount = accounts.find { it.userId == currentSessionId } ?: accounts.firstOrNull()
        val otherAccounts = accounts
            .filter { it.userId != currentAccount?.userId }
            .map { OtherAccount(user = it, unreadCount = 0) }
        return AccountSelectState(
            linkPillText = linkPillText,
            isRoomLink = isRoomLink,
            currentAccount = currentAccount,
            otherAccounts = otherAccounts,
            isAccountListExpanded = isAccountListExpanded,
            switchError = switchError,
        )
    }
}
