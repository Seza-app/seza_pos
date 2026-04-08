import com.android.build.gradle.LibraryExtension
import org.gradle.api.Project
import java.io.File

// Attempt to remove stale Gradle executionHistory lock files that can cause "No space left on device" failures.
// This runs at configuration time and will try to delete any executionHistory files under the project's .gradle directory.
try {
    val gradleDir = File(rootProject.projectDir, ".gradle")
    if (gradleDir.exists()) {
        gradleDir.walkTopDown()
            .filter { it.isFile && it.name == "executionHistory" }
            .forEach { file ->
                try {
                    if (file.delete()) {
                        println("Deleted stale Gradle executionHistory: ${file.path}")
                    } else {
                        println("Warning: failed to delete Gradle executionHistory: ${file.path}")
                    }
                } catch (t: Throwable) {
                    println("Warning: exception deleting ${file.path}: ${t.message}")
                }
            }
    }
} catch (t: Throwable) {
    println("Warning: exception while cleaning .gradle executionHistory: ${t.message}")
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.projectDirectory.dir("../build")
rootProject.layout.buildDirectory.set(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.set(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    tasks.withType<JavaCompile>().configureEach {
        // Silence noisy Java warnings coming from third-party Android plugins.
        options.compilerArgs.add("-Xlint:-options")
        options.compilerArgs.add("-Xlint:-deprecation")
    }
}

fun Project.manifestPackageOrNull(): String? {
    val manifest: File = file("src/main/AndroidManifest.xml")
    if (!manifest.exists()) return null
    val text = manifest.readText()
    val pkgRegex = Regex("""package\s*=\s*"([^"]+)"""")
    return pkgRegex.find(text)?.groupValues?.getOrNull(1)?.trim()?.takeIf { it.isNotEmpty() }
}

subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<LibraryExtension>("android") {
            if (namespace.isNullOrBlank()) {
                namespace = project.manifestPackageOrNull()
                    ?: "com.sezapay.legacy.${project.name.replace("-", "_")}"
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
