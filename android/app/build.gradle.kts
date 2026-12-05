import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "br.duhh.mega_lab"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "br.duhh.mega_lab"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Chave de release FORA do repositório (~/chaves-android), com a senha
    // no .properties ao lado dela. Sem o arquivo (CI, outro computador), o
    // release sai sem assinatura, de propósito: nunca com a chave de debug.
    val chaveRelease = File(System.getProperty("user.home"), "chaves-android/mega_lab.properties")
    signingConfigs {
        if (chaveRelease.isFile) {
            val p = Properties().apply { chaveRelease.inputStream().use { load(it) } }
            create("release") {
                storeFile = file(p.getProperty("storeFile"))
                storePassword = p.getProperty("storePassword")
                keyAlias = p.getProperty("keyAlias")
                keyPassword = p.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Bibliotecas do próprio Google (AndroidX), sem terceiros:
    // WorkManager agenda a checagem do resultado; core mostra a notificação.
    // Versões compatíveis com compileSdk 36 (core 1.19+ exige o 37).
    implementation("androidx.work:work-runtime:2.11.2")
    implementation("androidx.core:core:1.18.0")

    // Só para os testes do Conferencia.kt (rodam no computador, não vão no app).
    testImplementation("junit:junit:4.13.2")
}
