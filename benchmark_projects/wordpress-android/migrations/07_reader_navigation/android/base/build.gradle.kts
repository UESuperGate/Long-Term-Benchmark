plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wprn.base"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wprn.base"; minSdk = 23; targetSdk = 37; versionCode = 24100; versionName = "24.1-07_reader_navigation-base"; testApplicationId = "org.wordpress.benchmark.wprn.base.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
