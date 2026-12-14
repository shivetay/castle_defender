package com.shivetay.dunhold.icon

import android.content.ComponentName
import android.content.pm.PackageManager
import android.util.Log
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Wtyczka Android v2 „DunholdIcon” (ADR 0155): ikona gry na ekranie telefonu w motywie zimy.
 *
 * Ikony to dwa aliasy aktywności gry: zwykła [NORMAL_ALIAS] z szablonu Godota i zimowa [WINTER_ALIAS]
 * z manifestu tej wtyczki (domyślnie wyłączona). [set_icon] włącza jeden i wyłącza drugi.
 *
 * - Gra woła ją przy wyjściu do tła (LauncherIcon w grze), nie przy starcie: zmiana komponentu potrafi
 *   zamknąć aplikację, a w tle gracz tego nie widzi.
 * - Najpierw włącza nową ikonę, dopiero potem wyłącza starą, więc telefon nigdy nie zostaje bez ikony.
 * - Pisze tylko komponent, którego stan jest inny niż potrzebny. Zwykła ikona to stan domyślny z manifestu
 *   (bez trwałych zmian w telefonie), zima to jawne włączenie aliasu zimy i wyłączenie aliasu Godota.
 * - Komponenty są w pakiecie aplikacji (`packageName`, w debug APK inny niż w Google Play), a nazwy klas
 *   aliasów nie zależą od pakietu. Gdy któregoś aliasu nie ma, wtyczka niczego nie zmienia.
 * - Bez uprawnień i bez danych gracza.
 */
class DunholdIcon(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "DunholdIcon"
        /** `.GodotAppLauncher` z szablonu Godota (namespace com.godot.game, gradle_export_util.cpp). */
        const val NORMAL_ALIAS = "com.godot.game.GodotAppLauncher"
        /** Alias zimy z AndroidManifest.xml tej wtyczki. Nazwa na stałe (ADR 0155). */
        const val WINTER_ALIAS = "com.shivetay.dunhold.icon.WinterLauncher"
        const val NORMAL = "normal"
        const val WINTER = "winter"
    }

    override fun getPluginName(): String = "DunholdIcon"

    /**
     * Ustawia ikonę `normal` albo `winter`. Wynik: `changed` (coś zapisano), `unchanged` (już była),
     * `unavailable` (brak aktywności, aliasu albo nieznana nazwa) albo `error` (system odmówił).
     */
    @UsedByGodot
    fun set_icon(name: String): String {
        if (name != NORMAL && name != WINTER) {
            return "unavailable"
        }
        val ctx = activity ?: return "unavailable"
        val pm = ctx.packageManager
        val normal = ComponentName(ctx.packageName, NORMAL_ALIAS)
        val winter = ComponentName(ctx.packageName, WINTER_ALIAS)
        if (!exists(pm, normal) || !exists(pm, winter)) {
            Log.w(TAG, "set_icon: brak aliasu ikony")
            return "unavailable"
        }
        // pierwsza para to ikona, która ma być widoczna: zapisuje się przed wyłączeniem drugiej
        val steps = if (name == WINTER) {
            listOf(
                winter to PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                normal to PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            )
        } else {
            listOf(
                normal to PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
                winter to PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
            )
        }
        var changed = false
        try {
            for ((component, state) in steps) {
                if (pm.getComponentEnabledSetting(component) != state) {
                    pm.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
                    changed = true
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "set_icon: ${e.javaClass.simpleName}")
            return "error"
        }
        return if (changed) "changed" else "unchanged"
    }

    @Suppress("DEPRECATION") // wersja z ComponentInfoFlags jest dopiero od API 33, minSdk to 24
    private fun exists(pm: PackageManager, component: ComponentName): Boolean = try {
        pm.getActivityInfo(component, PackageManager.MATCH_DISABLED_COMPONENTS)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }
}
