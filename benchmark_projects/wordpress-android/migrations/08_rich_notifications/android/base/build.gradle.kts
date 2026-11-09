plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpnt.base"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpnt.base"; minSdk = 23; targetSdk = 37; versionCode = 24300; versionName = "24.3-08_rich_notifications-base"; testApplicationId = "org.wordpress.benchmark.wpnt.base.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
