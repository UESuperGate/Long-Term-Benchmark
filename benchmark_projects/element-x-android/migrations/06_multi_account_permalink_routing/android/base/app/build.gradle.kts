plugins { id("com.android.application"); kotlin("android") }

// The evaluator injects its own instrumentation sources at scoring time only.
val ltbEvaluatorDir: String? = providers.gradleProperty("ltb.evaluatorDir").orNull

android {
    namespace = "io.element.android.benchmark"
    compileSdk = 37
    defaultConfig {
        applicationId = "io.element.android.benchmark.permalinkrouting"
        minSdk = 23
        targetSdk = 37
        versionCode = 1
        versionName = "26.10.1"
        testInstrumentationRunner = "ltb.evaluator.LtbOwnerInstrumentation"
    }
    sourceSets {
        getByName("main") { kotlin.srcDirs("src/main/kotlin") }
        getByName("androidTest") { if (ltbEvaluatorDir != null) kotlin.srcDirs(ltbEvaluatorDir) }
    }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget = "17" }
}
