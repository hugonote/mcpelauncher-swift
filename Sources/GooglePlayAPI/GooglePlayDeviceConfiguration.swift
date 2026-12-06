import Foundation

enum GooglePlayDeviceConfiguration {
    static func proto(from state: GooglePlayDeviceState) -> GooglePlay_GSF_DeviceConfigurationProto {
        var config = GooglePlay_GSF_DeviceConfigurationProto()
        config.touchScreen = 3
        config.keyboard = 2
        config.navigation = 1
        config.screenLayout = 4
        config.hasHardKeyboard = false
        config.hasFiveWayNavigation = false
        config.screenDensity = 420
        config.glEsVersion = 0x30002
        config.systemSharedLibrary = systemSharedLibraries
        config.systemAvailableFeature = systemAvailableFeatures
        config.nativePlatform = state.supportedABIs
        config.screenWidth = 1080
        config.screenHeight = 2424
        config.systemSupportedLocale = systemSupportedLocales
        config.maxApkDownloadSizeMb = 1000
        config.smallestScreenWidthDp = 1080
        config.lowRamDevice = false
        config.totalMemoryBytes = 4_093_796_352
        config.maxNumOfCpuCores = 4
        config.newSystemAvailableFeature = systemAvailableFeatures.map { feature in
            var value = GooglePlay_GSF_DeviceFeatureWithGLVersion()
            value.name = feature
            value.glEsVersion = 0
            return value
        }
        config.screenLayout2 = 2
        config.keyguardDeviceSecure = false
        return config
    }

    private static let systemSharedLibraries = [
        "android.test.base",
        "android.test.mock",
        "com.vzw.apnlib",
        "android.hidl.manager-V1.0-java",
        "com.android.hotwordenrollment.common.util",
        "com.google.android.camera.experimental2024",
        "com.android.location.provider",
        "androidx.window.extensions",
        "android.net.ipsec.ike",
        "com.android.future.usb.accessory",
        "android.ext.shared",
        "javax.obex",
        "com.google.android.gms",
        "android.test.runner",
        "com.google.android.dialer.support",
        "org.apache.http.legacy",
        "com.android.cts.ctsshim.shared_library",
        "com.android.nfc_extras",
        "com.android.media.remotedisplay",
        "androidx.window.sidecar"
    ]

    private static let systemAvailableFeatures = [
        "android.hardware.sensor.proximity",
        "android.hardware.sensor.accelerometer",
        "android.software.controls",
        "android.hardware.faketouch",
        "android.software.telecom",
        "android.hardware.usb.accessory",
        "android.software.backup",
        "android.hardware.touchscreen",
        "android.hardware.touchscreen.multitouch",
        "android.software.print",
        "android.software.activities_on_secondary_displays",
        "android.hardware.wifi.rtt",
        "android.software.voice_recognizers",
        "android.software.picture_in_picture",
        "android.hardware.fingerprint",
        "android.hardware.sensor.gyroscope",
        "android.hardware.audio.low_latency",
        "android.hardware.security.model.compatible",
        "android.hardware.opengles.aep",
        "android.hardware.bluetooth",
        "android.hardware.camera.autofocus",
        "com.google.android.feature.GOOGLE_BUILD",
        "android.software.incremental_delivery",
        "android.hardware.usb.host",
        "android.hardware.audio.output",
        "android.software.verified_boot",
        "android.hardware.camera.flash",
        "android.hardware.camera.front",
        "android.hardware.sensor.hifi_sensors",
        "android.hardware.strongbox_keystore",
        "android.hardware.screen.portrait",
        "android.hardware.nfc",
        "android.hardware.sensor.stepdetector",
        "android.software.home_screen",
        "android.hardware.context_hub",
        "android.hardware.microphone",
        "android.software.autofill",
        "com.google.android.feature.PIXEL_EXPERIENCE",
        "android.hardware.bluetooth_le",
        "android.hardware.sensor.compass",
        "android.hardware.touchscreen.multitouch.jazzhand",
        "android.hardware.sensor.barometer",
        "android.software.app_widgets",
        "android.software.input_methods",
        "android.hardware.sensor.light",
        "android.hardware.vulkan.version",
        "android.software.companion_device_setup",
        "android.software.device_admin",
        "android.hardware.camera",
        "android.hardware.screen.landscape",
        "android.hardware.ram.normal",
        "android.software.managed_users",
        "android.software.webview",
        "android.hardware.sensor.stepcounter",
        "android.hardware.camera.any",
        "android.hardware.camera.capability.raw",
        "android.hardware.vulkan.compute",
        "android.hardware.touchscreen.multitouch.distinct",
        "android.hardware.location.network",
        "android.software.cts",
        "com.google.android.feature.GMS_GAME_SERVICE",
        "android.software.game_service",
        "android.hardware.wifi.direct",
        "android.software.live_wallpaper",
        "com.google.android.feature.GOOGLE_EXPERIENCE",
        "android.hardware.audio.pro",
        "android.hardware.location.gps",
        "android.software.midi",
        "android.hardware.nfc.any",
        "android.hardware.hardware_keystore",
        "android.hardware.wifi",
        "android.hardware.location",
        "android.hardware.vulkan.level",
        "android.software.secure_lock_screen",
        "android.hardware.telephony",
        "android.software.file_based_encryption"
    ]

    private static let systemSupportedLocales = [
        "af", "af_ZA", "am", "am_ET", "ar", "ar_EG", "az", "be", "bg", "bg_BG",
        "bn", "bs", "ca", "ca_ES", "cs", "cs_CZ", "da", "da_DK", "de", "de_DE",
        "el", "el_GR", "en", "en_AU", "en_CA", "en_GB", "en_IN", "en_US",
        "es", "es_419", "es_ES", "es_US", "et", "et_EE", "eu", "fa", "fa_IR",
        "fi", "fi_FI", "fil", "fil_PH", "fr", "fr_CA", "fr_FR", "gl", "gu",
        "he", "hi", "hi_IN", "hr", "hr_HR", "hu", "hu_HU", "in", "in_ID",
        "is", "it", "it_IT", "iw", "iw_IL", "ja", "ja_JP", "ka", "kk",
        "km", "kn", "ko", "ko_KR", "lo", "lt", "lt_LT", "lv", "lv_LV",
        "mk", "ml", "mr", "ms", "ms_MY", "nb", "nb_NO", "nl", "nl_NL",
        "pa", "pl", "pl_PL", "pt", "pt_BR", "pt_PT", "ro", "ro_RO",
        "ru", "ru_RU", "sk", "sk_SK", "sl", "sl_SI", "sr", "sr_RS",
        "sv", "sv_SE", "ta", "te", "th", "th_TH", "tr", "tr_TR", "uk",
        "uk_UA", "ur", "uz", "vi", "vi_VN", "zh_CN", "zh_HK", "zh_TW"
    ]
}
