group = "com.identixia.identixia_facesdk"
version = "1.3.0-beta.2"

buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.android.tools.build:gradle:8.5.2")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:2.0.21")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
        maven {
            name = "IdentixiaPackages"
            url = uri(
                System.getenv("IDENTIXIA_PACKAGES_URL")
                    ?: "https://maven.pkg.github.com/identixia-IDV/facesdk-android",
            )
            credentials {
                username = (findProperty("gpr.user") as String?) ?: System.getenv("GPR_USER")
                password = (findProperty("gpr.key") as String?) ?: System.getenv("GPR_KEY")
            }
        }
    }
}

apply(plugin = "com.android.library")
apply(plugin = "org.jetbrains.kotlin.android")

android {
    namespace = "com.identixia.identixia_facesdk"
    compileSdk = 34

    defaultConfig {
        minSdk = 24
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    sourceSets {
        getByName("main").java.srcDirs("src/main/kotlin")
    }
}

dependencies {
    implementation(platform("com.identixia:facesdk-bom:1.3.0"))
    implementation("com.identixia:facesdk-engine")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
}