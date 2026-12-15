package com.shivetay.dunhold.ads

import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.gms.ads.rewarded.ServerSideVerificationOptions
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Wtyczka Android v2 „DunholdAds” (#33, ADR 0074): reklamy z nagrodą AdMob (tylko format rewarded) i zgody RODO
 * przez Google UMP.
 *
 * - App ID i id jednostki rewarded są w manifeście (`com.google.android.gms.ads.APPLICATION_ID`, [META_UNIT]);
 *   dokłada je eksport z `config/admob.cfg`, a bez pliku testowe id Google.
 * - Kolejność: [request_consent] (formularz UMP, gdy prawo go wymaga) → [load_rewarded] → [show_rewarded].
 *   Mobile Ads startuje dopiero, gdy UMP pozwala prosić o reklamy.
 * - Co uruchomienie gra woła [refresh_consent_info] (ADR 0153): sam stan zgód UMP, bez formularza i bez Mobile Ads,
 *   żeby przycisk Prywatność reklam był tylko tam, gdzie prawo go wymaga ([privacy_options_required]).
 * - Nagrodę przyznaje serwer po SSV: [show_rewarded] przekazuje AdMob `user_id` (id gracza) i `custom_data`
 *   (nonce z serwera). Sygnał `reward_earned` mówi tylko, że gracz obejrzał reklamę; gra i tak czeka na serwer.
 * - Do logów idą tylko kody błędów, bez id gracza i nonce.
 */
class DunholdAds(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "DunholdAds"
        const val META_APP = "com.google.android.gms.ads.APPLICATION_ID"
        const val META_UNIT = "dunhold.ads.rewarded_unit"
        /** Testowa jednostka rewarded Google: reklamy działają, ale bez SSV na nasz serwer. */
        const val TEST_UNIT = "ca-app-pub-3940256099942544/5224354917"
        /** Kody `privacy_options_closed` (AdNet.ERROR_TEXT w grze). */
        const val PRIVACY_NOT_REQUIRED = "privacy_not_required"
        const val PRIVACY_UNAVAILABLE = "privacy_unavailable"
    }

    private var unitId = ""
    private var appId = ""
    private var metaRead = false
    private var adsStarted = false
    private var loading = false
    private var rewarded: RewardedAd? = null
    /** Rośnie po każdym pokazanym formularzu zgód: reklama wczytana przy starych zgodach przepada. */
    private var consentEpoch = 0

    override fun getPluginName(): String = "DunholdAds"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("consent_finished", Boolean::class.javaObjectType, String::class.java),
        SignalInfo("ad_loaded"),
        SignalInfo("ad_failed_to_load", Integer::class.javaObjectType),
        SignalInfo("ad_failed_to_show", Integer::class.javaObjectType),
        SignalInfo("reward_earned"),
        SignalInfo("ad_closed", Boolean::class.javaObjectType),
        SignalInfo("privacy_options_closed", String::class.java),
        SignalInfo("consent_info_updated"),
    )

    private fun readMeta(ctx: Context) {
        if (metaRead) {
            return
        }
        metaRead = true
        try {
            @Suppress("DEPRECATION")
            val meta = ctx.packageManager.getApplicationInfo(ctx.packageName, PackageManager.GET_META_DATA).metaData
            appId = meta?.getString(META_APP) ?: ""
            unitId = meta?.getString(META_UNIT) ?: ""
        } catch (e: PackageManager.NameNotFoundException) {
            Log.w(TAG, "meta_missing")
        }
    }

    private fun consentInfo(ctx: Context): ConsentInformation = UserMessagingPlatform.getConsentInformation(ctx)

    /** Czy eksport dał App ID i jednostkę rewarded. */
    @UsedByGodot
    fun is_configured(): Boolean {
        val ctx = context ?: return false
        readMeta(ctx)
        return appId.isNotEmpty() && unitId.isNotEmpty()
    }

    /** Czy to testowa jednostka Google (reklamy bez SSV na nasz serwer). */
    @UsedByGodot
    fun is_test_unit(): Boolean {
        is_configured()
        return unitId == TEST_UNIT
    }

    /**
     * Aktualizuje stan zgód UMP i pokazuje formularz, gdy jest wymagany. Wynik przychodzi sygnałem
     * `consent_finished(can_request_ads, błąd)`. Przy błędzie UMP decyduje zapisany wcześniej stan zgód, a `błąd` to
     * etap i numer z UMP (`consent_update:2`, `consent_form:4`; -1: brak ekranu albo konfiguracji), pusty bez błędu.
     */
    @UsedByGodot
    fun request_consent() {
        val act = activity
        if (act == null || !is_configured()) {
            emitSignal("consent_finished", false, "consent_update:-1")
            return
        }
        act.runOnUiThread {
            val info = consentInfo(act)
            val params = ConsentRequestParameters.Builder().build()
            info.requestConsentInfoUpdate(act, params, {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(act) { formError ->
                    if (formError != null) {
                        Log.w(TAG, "consent_form ${formError.errorCode}")
                    }
                    finishConsent(act, if (formError != null) "consent_form:${formError.errorCode}" else "")
                }
            }, { requestError ->
                Log.w(TAG, "consent_update ${requestError.errorCode}")
                finishConsent(act, "consent_update:${requestError.errorCode}")
            })
        }
    }

    /**
     * Odświeża stan zgód UMP (`requestConsentInfoUpdate`) bez formularza i bez startu Mobile Ads (ADR 0153). Po
     * odpowiedzi, także po błędzie (offline: zostaje stan zapisany przez UMP), sygnał `consent_info_updated`; gra
     * czyta wtedy [privacy_options_required].
     */
    @UsedByGodot
    fun refresh_consent_info() {
        val act = activity
        if (act == null || !is_configured()) {
            emitSignal("consent_info_updated")
            return
        }
        act.runOnUiThread {
            consentInfo(act).requestConsentInfoUpdate(act, ConsentRequestParameters.Builder().build(), {
                emitSignal("consent_info_updated")
            }, { requestError ->
                Log.w(TAG, "consent_refresh ${requestError.errorCode}")
                emitSignal("consent_info_updated")
            })
        }
    }

    private fun finishConsent(ctx: Context, error: String) {
        val can = consentInfo(ctx).canRequestAds()
        if (can) {
            startAds(ctx)
        }
        emitSignal("consent_finished", can, error)
    }

    private fun startAds(ctx: Context) {
        if (adsStarted) {
            return
        }
        adsStarted = true
        MobileAds.initialize(ctx) {}
    }

    /** Czy UMP pozwala prosić o reklamy (stan zapisany na urządzeniu). */
    @UsedByGodot
    fun can_request_ads(): Boolean {
        val ctx = context ?: return false
        return is_configured() && consentInfo(ctx).canRequestAds()
    }

    /** Czy gra musi mieć przycisk Prywatność reklam (prawo w kraju gracza; stan z ostatniego odświeżenia UMP). */
    @UsedByGodot
    fun privacy_options_required(): Boolean {
        val ctx = context ?: return false
        return is_configured() && consentInfo(ctx).privacyOptionsRequirementStatus ==
            ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
    }

    /**
     * Formularz zmiany zgód (#945). UMP pokazuje go dopiero po `requestConsentInfoUpdate` w tej sesji aplikacji,
     * a gra prosi o zgody tylko przy pierwszej reklamie, więc stan zgód odświeża się tu przed formularzem.
     * Po zamknięciu sygnał `privacy_options_closed(kod)`: pusty, gdy formularz był pokazany, [PRIVACY_NOT_REQUIRED],
     * gdy prawo w kraju gracza go nie wymaga, albo [PRIVACY_UNAVAILABLE] przy błędzie UMP,
     * z numerem po dwukropku (`privacy_unavailable:2`).
     */
    @UsedByGodot
    fun show_privacy_options() {
        val act = activity
        if (act == null || !is_configured()) {
            emitSignal("privacy_options_closed", PRIVACY_UNAVAILABLE)
            return
        }
        act.runOnUiThread {
            val info = consentInfo(act)
            info.requestConsentInfoUpdate(act, ConsentRequestParameters.Builder().build(), {
                if (info.privacyOptionsRequirementStatus !=
                    ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
                ) {
                    emitSignal("privacy_options_closed", PRIVACY_NOT_REQUIRED)
                    return@requestConsentInfoUpdate
                }
                UserMessagingPlatform.showPrivacyOptionsForm(act) { formError ->
                    if (formError != null) {
                        Log.w(TAG, "privacy_form ${formError.errorCode}")
                        emitSignal("privacy_options_closed", "$PRIVACY_UNAVAILABLE:${formError.errorCode}")
                        return@showPrivacyOptionsForm
                    }
                    // gracz mógł zmienić albo cofnąć zgodę: reklama wczytana przy starych zgodach przepada, a trwające
                    // wczytanie odrzuci wynik (consentEpoch), więc następna próba wczyta nową
                    rewarded = null
                    consentEpoch++
                    if (info.canRequestAds()) {
                        startAds(act)
                    }
                    emitSignal("privacy_options_closed", "")
                }
            }, { requestError ->
                Log.w(TAG, "privacy_update ${requestError.errorCode}")
                emitSignal("privacy_options_closed", "$PRIVACY_UNAVAILABLE:${requestError.errorCode}")
            })
        }
    }

    /** Czy reklama jest wczytana i gotowa do pokazania. */
    @UsedByGodot
    fun is_loaded(): Boolean = rewarded != null

    /**
     * Wczytuje reklamę rewarded; wynik sygnałem `ad_loaded` albo `ad_failed_to_load(kod)`. Wywołanie w trakcie
     * wczytywania nie startuje drugiego: wynik trwającego wczytania przychodzi tym samym sygnałem, który słyszą
     * wszyscy podłączeni, więc nikt nie czeka bez odpowiedzi.
     */
    @UsedByGodot
    fun load_rewarded() {
        val act = activity
        if (act == null || !can_request_ads()) {
            emitSignal("ad_failed_to_load", -1)
            return
        }
        if (rewarded != null) {
            emitSignal("ad_loaded")
            return
        }
        if (loading) {
            // trwające wczytanie i tak wyśle ad_loaded albo ad_failed_to_load
            return
        }
        loading = true
        act.runOnUiThread {
            startAds(act)
            val epoch = consentEpoch
            RewardedAd.load(act, unitId, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
                override fun onAdLoaded(ad: RewardedAd) {
                    loading = false
                    if (epoch != consentEpoch) {
                        // wczytana przy zgodach sprzed formularza: nowa przy obecnych zgodach (ktoś mógł już na nią czekać)
                        load_rewarded()
                        return
                    }
                    rewarded = ad
                    emitSignal("ad_loaded")
                }

                override fun onAdFailedToLoad(error: LoadAdError) {
                    loading = false
                    rewarded = null
                    Log.w(TAG, "load ${error.code}")
                    emitSignal("ad_failed_to_load", error.code)
                }
            })
        }
    }

    /**
     * Pokazuje wczytaną reklamę z danymi SSV: `userId` (id gracza) i `customData` (nonce z serwera). Po obejrzeniu
     * sygnał `reward_earned`, po zamknięciu `ad_closed(obejrzana)`; błąd pokazu to `ad_failed_to_show(kod)`.
     * Reklama jest jednorazowa: kolejną trzeba wczytać od nowa.
     */
    @UsedByGodot
    fun show_rewarded(userId: String, customData: String) {
        val act = activity
        val ad = rewarded
        if (act == null || ad == null) {
            emitSignal("ad_failed_to_show", -1)
            return
        }
        rewarded = null
        var earned = false
        act.runOnUiThread {
            ad.setServerSideVerificationOptions(
                ServerSideVerificationOptions.Builder().setUserId(userId).setCustomData(customData).build()
            )
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    emitSignal("ad_closed", earned)
                }

                override fun onAdFailedToShowFullScreenContent(adError: AdError) {
                    Log.w(TAG, "show ${adError.code}")
                    emitSignal("ad_failed_to_show", adError.code)
                }
            }
            ad.show(act) { _ ->
                earned = true
                emitSignal("reward_earned")
            }
        }
    }
}
