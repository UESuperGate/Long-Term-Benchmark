plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpsm.base"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpsm.base"; minSdk = 23; targetSdk = 37; versionCode = 24100; versionName = "24.1-06_site_monitoring-base"; testApplicationId = "org.wordpress.benchmark.wpsm.base.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
