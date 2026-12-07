package cn.kebiao.keda_kebiao

import android.content.Context
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.widget.RemoteViews

/**
 * Widget palette derived from the in-app appearance (themeMode + colorStyle)
 * that Flutter writes into the widget snapshot. The seed color is always
 * Azure (#007AFF), so only brightness + color style vary.
 *
 * Frosted glass: the card background is a translucent fill; launchers that
 * blur behind widgets (ColorOS / Pixel) render it as frosted glass. True
 * live blur is not available to widgets via public API, so the translucency
 * is the mechanism — the launcher does the blur.
 */
data class WidgetPalette(
    val bgRes: Int,
    val title: Int,
    val meta: Int,
    val sub: Int,
    val accent: Int,
    val accentSoft: Int,
    val divider: Int,
    val cardTint: Int,
    val pillTint: Int,
    val pillSolid: Int,
    val pillSolidText: Int,
    val barTint: Int,
)

object WidgetTheme {
    fun resolve(context: Context): WidgetPalette {
        val (mode, style) = WidgetStore.appearance(context)
        val dark = when (mode) {
            "dark" -> true
            "light" -> false
            // themeMode.system (or unknown): follow the device right now,
            // so a night flip is picked up by the 30-min onUpdate even
            // without the app running.
            else ->
                (context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK) ==
                    Configuration.UI_MODE_NIGHT_YES
        }
        return palette(dark, style)
    }

    private fun palette(dark: Boolean, style: String): WidgetPalette {
        val mono = style == "monochrome"
        val soft = style == "soft"
        // Accent follows the app's color style; the seed is always Azure.
        val accent = when {
            mono -> if (dark) Color.rgb(0xF1, 0xF5, 0xF9) else Color.rgb(0x0F, 0x17, 0x2A)
            soft -> if (dark) Color.rgb(0x6E, 0xA8, 0xFE) else Color.rgb(0x3B, 0x82, 0xF6)
            dark -> Color.rgb(0x3C, 0xA9, 0xFE)
            else -> Color.rgb(0x00, 0x7A, 0xFF)
        }
        // Text on a tinted pill: the accent itself in light mode, a lighter
        // step in dark mode so it stays legible on the translucent tint.
        val accentSoft = when {
            mono -> accent
            soft -> if (dark) Color.rgb(0x93, 0xB8, 0xFE) else accent
            dark -> Color.rgb(0x7C, 0xC4, 0xFF)
            else -> accent
        }
        fun withAlpha(color: Int, alpha: Int): Int =
            Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color))

        return WidgetPalette(
            bgRes = if (dark) R.drawable.widget_bg_glass_dark else R.drawable.widget_bg_glass_light,
            title = if (dark) Color.rgb(0xF8, 0xFA, 0xFC) else Color.rgb(0x0F, 0x17, 0x2A),
            meta = if (dark) Color.rgb(0x94, 0xA3, 0xB8) else Color.rgb(0x64, 0x74, 0x8B),
            sub = if (dark) Color.rgb(0xCB, 0xD5, 0xE1) else Color.rgb(0x47, 0x55, 0x69),
            accent = accent,
            accentSoft = accentSoft,
            divider = withAlpha(accent, if (dark) 0x26 else 0x12),
            cardTint = if (dark) Color.argb(0x40, 0xFF, 0xFF, 0xFF) else Color.argb(0xCC, 0xFF, 0xFF, 0xFF),
            pillTint = withAlpha(accent, if (dark) 0x26 else 0x16),
            pillSolid = accent,
            // A near-white solid pill (dark monochrome) needs dark text.
            pillSolidText = if (dark && mono) Color.rgb(0x0F, 0x17, 0x2A) else Color.WHITE,
            barTint = accent,
        )
    }
}

/** Tint a white-base drawable (pill / card / dot) to the themed color. */
fun RemoteViews.tintBg(viewId: Int, color: Int) {
    setColorStateList(viewId, "setBackgroundTintList", ColorStateList.valueOf(color))
}
