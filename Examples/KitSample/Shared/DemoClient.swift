import DedicationsDomain
import DedicationsKit

enum DemoClient {
    static func make(language: String) -> DedicationsClient? {
        guard
            let applicationID = try? ApplicationID("kit-sample"),
            let language = try? LanguageIdentifier(language)
        else {
            return nil
        }
        return DedicationsClient(
            applicationID: applicationID,
            source: DemoContentSource(),
            cache: MemoryDedicationsCache(),
            language: language
        )
    }
}
