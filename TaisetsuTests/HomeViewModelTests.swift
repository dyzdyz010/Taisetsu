import Foundation
import SwiftData
import Testing

@testable import Taisetsu
@testable import TaisetsuCore

@MainActor
struct HomeViewModelTests {
    @Test func loadMovesFromEmptyToContent() throws {
        let repository = try makeRepository()
        let viewModel = HomeViewModel(repository: repository, now: { Self.referenceDate })
        viewModel.load()
        #expect(viewModel.state == .empty)

        var draft = AnniversaryDraft()
        draft.title = "明天"
        draft.date = AnniversaryDate(year: 2026, month: 8, day: 4)
        _ = try repository.save(draft: draft)
        viewModel.load()
        #expect(viewModel.state == .content)
        #expect(viewModel.hero?.record.title == "明天")
    }

    @Test func queryAndPinRefreshVisibleSections() throws {
        let repository = try makeRepository()
        for (title, day) in [("生日", 4), ("旅行", 5)] {
            var draft = AnniversaryDraft()
            draft.title = title
            draft.date = AnniversaryDate(year: 2026, month: 8, day: day)
            _ = try repository.save(draft: draft)
        }
        let viewModel = HomeViewModel(repository: repository, now: { Self.referenceDate })
        viewModel.load()
        viewModel.query = "旅行"
        #expect(viewModel.sections.upcoming.map(\.record.title) == ["旅行"])

        let travelID = try #require(viewModel.sections.upcoming.first?.id)
        try viewModel.setPinned(id: travelID, isPinned: true)
        #expect(viewModel.sections.pinned.map(\.record.title) == ["旅行"])
    }

    @Test func loadCachesCategoryAndTagReferenceData() throws {
        let repository = try makeRepository()
        let category = try repository.saveCategory(
            name: "Family",
            symbolName: "person.2",
            colorToken: "blue"
        )
        let tag = try repository.saveTag(name: "Annual")
        let viewModel = HomeViewModel(repository: repository, now: { Self.referenceDate })

        viewModel.load()

        #expect(viewModel.categories.map(\.id) == [category.id])
        #expect(viewModel.tags.map(\.id) == [tag.id])
    }

    @Test func filteringReusesTheLoadedOccurrenceProjection() throws {
        let repository = try makeRepository()
        var draft = AnniversaryDraft()
        draft.title = "Trip"
        _ = try repository.save(draft: draft)
        var projectionCount = 0
        let viewModel = HomeViewModel(
            repository: repository,
            now: { Self.referenceDate },
            project: { records, referenceDate, timeZone in
                projectionCount += 1
                return try AnniversaryOrdering().sections(
                    records: records,
                    relativeTo: referenceDate,
                    timeZone: timeZone
                )
            }
        )

        viewModel.load()
        viewModel.query = "Trip"
        viewModel.query = "Missing"
        viewModel.categoryID = UUID()

        #expect(projectionCount == 1)
    }

    @Test func detailKeepsSelectionHiddenByFiltersAndFallsBackToHeroOnlyWithoutOne() throws {
        let repository = try makeRepository()
        for (title, day) in [("生日", 4), ("旅行", 5)] {
            var draft = AnniversaryDraft()
            draft.title = title
            draft.date = AnniversaryDate(year: 2026, month: 8, day: day)
            _ = try repository.save(draft: draft)
        }
        let viewModel = HomeViewModel(repository: repository, now: { Self.referenceDate })
        viewModel.load()
        let travelID = try #require(viewModel.sections.all.first { $0.record.title == "旅行" }?.id)

        #expect(viewModel.detailPresentation(selectedID: nil)?.record.title == "生日")
        #expect(viewModel.detailPresentation(selectedID: travelID)?.record.title == "旅行")
        #expect(viewModel.detailPresentation(selectedID: UUID()) == nil)

        viewModel.query = "生日"
        #expect(viewModel.detailPresentation(selectedID: travelID)?.record.title == "旅行")
        #expect(viewModel.containsRecord(id: travelID))

        try viewModel.delete(id: travelID)
        #expect(!viewModel.containsRecord(id: travelID))
    }

    @Test func activeFilterReflectsCategoryAndTags() throws {
        let viewModel = HomeViewModel(repository: try makeRepository(), now: { Self.referenceDate })
        #expect(!viewModel.hasActiveFilter)

        viewModel.categoryID = UUID()
        #expect(viewModel.hasActiveFilter)

        viewModel.categoryID = nil
        viewModel.requiredTagIDs = [UUID()]
        #expect(viewModel.hasActiveFilter)
    }

    private func makeRepository() throws -> AnniversaryRepository {
        AnniversaryRepository(context: ModelContext(try ModelContainerFactory.makeInMemory()))
    }

    private static let referenceDate = ISO8601DateFormatter().date(from: "2026-08-03T00:00:00Z")!
}
