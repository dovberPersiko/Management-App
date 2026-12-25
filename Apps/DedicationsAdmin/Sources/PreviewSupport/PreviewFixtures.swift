import DedicationsAdminPresentation
import DedicationsDomain
import Foundation

#if DEBUG
    enum PreviewFixtures {
        static let applications: [Application] = {
            do {
                let english = try LanguageIdentifier("en")
                let hebrew = try LanguageIdentifier("he")
                let date = Date(timeIntervalSince1970: 1_700_000_000)
                return [
                    try Application(
                        id: ApplicationID("daily-wisdom"),
                        name: "Daily Wisdom",
                        bundleIdentifier: "com.example.daily-wisdom",
                        supportedLanguages: [english, hebrew],
                        defaultLanguage: english,
                        isActive: true,
                        createdAt: date,
                        updatedAt: date
                    ),
                    try Application(
                        id: ApplicationID("community-prayers"),
                        name: "Community Prayers",
                        bundleIdentifier: "com.example.community-prayers",
                        supportedLanguages: [english, hebrew],
                        defaultLanguage: hebrew,
                        isActive: false,
                        createdAt: date,
                        updatedAt: date
                    ),
                ]
            } catch {
                assertionFailure("Invalid preview fixture: \(error)")
                return []
            }
        }()

        static let dedicationTypes: [DedicationType] = {
            do {
                return [
                    try DedicationType(
                        id: DedicationTypeID("memorial"),
                        localizedTitles: [LanguageIdentifier("he"): "לעילוי נשמת"],
                        sortOrder: 0,
                        isActive: true
                    )
                ]
            } catch {
                assertionFailure("Invalid preview type: \(error)")
                return []
            }
        }()

        static let records: [DedicationRecord] = {
            do {
                let english = try LanguageIdentifier("en")
                let hebrew = try LanguageIdentifier("he")
                let date = Date(timeIntervalSince1970: 1_700_000_000)
                return try ["Sarah Cohen", "David Levi", "Rivka Mizrahi"].enumerated().map {
                    index, name in
                    try DedicationRecord(
                        newDraft: DedicationContent(
                            typeId: DedicationTypeID("memorial"),
                            translations: [
                                english: DedicationTranslation(
                                    title: "In memory of", name: name),
                                hebrew: DedicationTranslation(
                                    title: "לעילוי נשמת", name: name),
                            ],
                            isFeatured: index == 0,
                            placements: [.dedicationsScreen],
                            schedule: .permanent
                        ),
                        id: DedicationID("sample-\(index + 1)"),
                        applicationId: ApplicationID("daily-wisdom"),
                        sortOrder: index * DisplayOrder.spacing,
                        createdAt: date
                    )
                }
            } catch {
                assertionFailure("Invalid preview record: \(error)")
                return []
            }
        }()

        @MainActor
        static func dedicationsViewModel() -> DedicationsViewModel {
            DedicationsViewModel(
                records: PreviewDedicationRecordsRepository(),
                applications: PreviewApplicationsRepository(),
                types: PreviewDedicationTypesRepository()
            )
        }

        static let applicationSummaries: [ApplicationSummary] = {
            guard applications.count == 2 else {
                return []
            }
            do {
                return try [
                    ApplicationSummary(
                        application: applications[0],
                        dedicationCount: 12
                    ),
                    ApplicationSummary(
                        application: applications[1],
                        dedicationCount: 0
                    ),
                ]
            } catch {
                assertionFailure("Invalid preview summary: \(error)")
                return []
            }
        }()
    }
#endif
