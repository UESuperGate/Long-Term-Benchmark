/*
 * Focused port of libraries/matrixui/components/switchaccount/OtherAccount.
 */
package io.element.android.libraries.matrix.ui

import io.element.android.libraries.matrix.api.MatrixUser

data class OtherAccount(
    val user: MatrixUser,
    val unreadCount: Int = 0,
)
