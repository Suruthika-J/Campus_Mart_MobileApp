allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// ✅ REMOVED: subprojects { project.evaluationDependsOn(":app") }
// This caused the 'generateLockfiles' duplicate task conflict with Flutter's gradle plugin.

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}