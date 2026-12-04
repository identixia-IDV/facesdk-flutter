group = "com.identixia.identixia_facesdk"
version = "1.3.0-beta.9"

rootProject.allprojects {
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

plugins {
    id("com.android.library")
}

android {
    namespace = "com.identixia.identixia_facesdk"
    compileSdk = 35

    defaultConfig {
        minSdk = 24
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main").java.srcDirs("src/main/kotlin")
    }

}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(platform("com.identixia:facesdk-bom:1.3.0"))
    implementation("com.identixia:facesdk-engine")
    // Ready-made Compose flows: the binder launches FaceFlowActivity so a Flutter
    // app shows the same capture / liveness UI as the native sample.
    implementation("com.identixia:facesdk-ui:1.3.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
}
