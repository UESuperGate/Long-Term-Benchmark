package org.wordpress.android.databinding

import android.content.Context
import android.content.res.ColorStateList
import android.view.LayoutInflater
import android.view.ViewGroup
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class AvatarView(context: Context) : ImageView(context) { var strokeColor: ColorStateList? = null }

class ItemChooseSiteBinding private constructor(val root: LinearLayout) {
    val avatar = AvatarView(root.context)
    val header = TextView(root.context).apply { layoutParams = ViewGroup.MarginLayoutParams(-1, -2) }
    val textTitle = TextView(root.context)
    val textDomain = TextView(root.context)
    val pin = ImageButton(root.context)
    val layoutContainer = LinearLayout(root.context)
    init {
        root.orientation = LinearLayout.VERTICAL
        layoutContainer.orientation = LinearLayout.HORIZONTAL
        layoutContainer.minimumHeight = 64
        layoutContainer.addView(avatar, LinearLayout.LayoutParams(40, 40))
        layoutContainer.addView(textTitle, LinearLayout.LayoutParams(0, -2, 1f))
        layoutContainer.addView(textDomain, LinearLayout.LayoutParams(0, -2, 1f))
        layoutContainer.addView(pin, LinearLayout.LayoutParams(64, 64))
        root.addView(header); root.addView(layoutContainer, LinearLayout.LayoutParams(-1, -2))
    }
    companion object {
        fun inflate(inflater: LayoutInflater, parent: ViewGroup, attach: Boolean): ItemChooseSiteBinding =
            ItemChooseSiteBinding(LinearLayout(parent.context)).also { if (attach) parent.addView(it.root) }
        fun create(context: Context): ItemChooseSiteBinding = ItemChooseSiteBinding(LinearLayout(context))
    }
}
