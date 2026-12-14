import Foundation

// Sýna runs under its own app ID and data folder. The first time it starts, it carries over the settings, learned taps
// and saved calibration from the app ID and folder it used before, so nothing has to be set up again.
enum LegacyMigration {
    static let legacyDefaultsDomain="local.airpointer"
    static let legacyFolderName="AirPointer"
    static let doneKey="migratedFromLegacyApp"

    static func run(defaults:UserDefaults = .standard,fileManager:FileManager = .default) {
        guard !defaults.bool(forKey:doneKey) else{return}
        defer{defaults.set(true,forKey:doneKey)}
        // Only carry over into a fresh install, never over settings Sýna already has.
        if defaults.object(forKey:"setupComplete")==nil,
           let old=UserDefaults.standard.persistentDomain(forName:legacyDefaultsDomain),!old.isEmpty {
            for (key,value) in old where defaults.object(forKey:key)==nil{defaults.set(value,forKey:key)}
        }
        let support=fileManager.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        let old=support.appendingPathComponent(legacyFolderName,isDirectory:true)
        if fileManager.fileExists(atPath:old.path),!fileManager.fileExists(atPath:airPointerDataFolder.path) {
            try? fileManager.copyItem(at:old,to:airPointerDataFolder)
        }
    }
}
