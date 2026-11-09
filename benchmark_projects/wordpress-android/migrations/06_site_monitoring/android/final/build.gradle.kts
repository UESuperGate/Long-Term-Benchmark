plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpsm.finalapp"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpsm.finalapp"; minSdk = 23; targetSdk = 37; versionCode = 24200; versionName = "24.2-06_site_monitoring-final"; testApplicationId = "org.wordpress.benchmark.wpsm.finalapp.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
