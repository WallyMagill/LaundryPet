import Foundation

extension AppModel {
    func petEditorDraft(id: UUID) -> PetEditorDraft? {
        guard let snapshot = petSnapshot(id: id) else { return nil }
        return PetEditorDraft(
            companionName: snapshot.pet.name,
            responsibilityKind: responsibilityKind(from: snapshot.pet.responsibility),
            category: categoryDraft(from: snapshot.pet.responsibility),
            responsibilityName: customResponsibilityName(from: snapshot.pet.responsibility),
            cadence: cadenceDraft(from: snapshot.routine.recurrence),
            routineTemplate: routineTemplate(for: snapshot.routine),
            routine: routineDraft(from: snapshot.routine)
        )
    }

    func domainRoutine(
        from draft: RoutineEditorDraft,
        id: UUID,
        recurrence: LaundryDomain.RecurrenceRule
    ) throws -> LaundryDomain.LaundryRoutine {
        let steps = try draft.steps.map { step in
            let kind: LaundryDomain.RoutineStep.Kind = switch step.kind {
            case .wash:
                .wash
            case .dry:
                .dry
            case .hangDry:
                .hangDry
            case .putAway:
                .putAway
            case .custom:
                .custom(step.customName)
            }
            let behavior: LaundryDomain.RoutineStep.Behavior
            if step.isTimed {
                behavior = .timed(duration: TimeInterval(step.durationMinutes ?? 0) * 60)
            } else {
                behavior = .manual
            }
            return try LaundryDomain.RoutineStep(id: step.id, kind: kind, behavior: behavior)
        }
        return try LaundryDomain.LaundryRoutine(
            id: id,
            name: draft.name,
            steps: steps,
            recurrence: recurrence
        )
    }

    func responsibility(from draft: PetEditorDraft) -> LaundryDomain.LaundryResponsibility {
        switch draft.responsibilityKind {
        case .person:
            .person(draft.responsibilityName)
        case .category:
            .category(category(from: draft))
        }
    }

    func recurrence(from draft: PetCadenceDraft) -> LaundryDomain.RecurrenceRule {
        switch draft.kind {
        case .everyFewDays:
            .everyDays(draft.intervalDays)
        case .weekly:
            .weekly(
                weekday: LaundryDomain.Weekday(rawValue: draft.weekday) ?? .sunday,
                interval: 1
            )
        case .asNeeded:
            .asNeeded
        }
    }

    func cadenceSummary(_ recurrence: LaundryDomain.RecurrenceRule) -> String {
        cadenceDraft(from: recurrence).summary
    }
}

private extension AppModel {
    func category(from draft: PetEditorDraft) -> LaundryDomain.LaundryCategory {
        switch draft.category {
        case .everydayClothes:
            .everydayClothes
        case .towels:
            .towels
        case .sheets:
            .sheets
        case .delicates:
            .delicates
        case .activewear:
            .activewear
        case .other:
            .custom(draft.responsibilityName)
        }
    }

    func routineDraft(from routine: LaundryDomain.LaundryRoutine) -> RoutineEditorDraft {
        RoutineEditorDraft(
            name: routine.name,
            steps: routine.steps.map { step in
                let kind: RoutineStepKindDraft = switch step.kind {
                case .wash:
                    .wash
                case .dry:
                    .dry
                case .hangDry:
                    .hangDry
                case .putAway:
                    .putAway
                case .custom:
                    .custom
                }
                let customName: String = if case let .custom(name) = step.kind { name } else { "" }
                return RoutineStepDraft(
                    id: step.id,
                    kind: kind,
                    customName: customName,
                    isTimed: step.isTimed,
                    durationMinutes: step.duration.map { Int($0 / 60) }
                )
            }
        )
    }

    func cadenceDraft(from recurrence: LaundryDomain.RecurrenceRule) -> PetCadenceDraft {
        switch recurrence {
        case let .everyDays(days):
            PetCadenceDraft(kind: .everyFewDays, intervalDays: days)
        case let .weekly(weekday, _):
            PetCadenceDraft(kind: .weekly, weekday: weekday.rawValue)
        case .asNeeded:
            PetCadenceDraft(kind: .asNeeded)
        }
    }

    func responsibilityKind(
        from responsibility: LaundryDomain.LaundryResponsibility
    ) -> LaundryResponsibilityKindDraft {
        if case .person = responsibility { return .person }
        return .category
    }

    func categoryDraft(
        from responsibility: LaundryDomain.LaundryResponsibility
    ) -> LaundryCategoryDraft {
        guard case let .category(category) = responsibility else { return .other }
        switch category {
        case .everydayClothes:
            return LaundryCategoryDraft.everydayClothes
        case .towels:
            return LaundryCategoryDraft.towels
        case .sheets:
            return LaundryCategoryDraft.sheets
        case .delicates:
            return LaundryCategoryDraft.delicates
        case .activewear:
            return LaundryCategoryDraft.activewear
        case .custom:
            return LaundryCategoryDraft.other
        }
    }

    func customResponsibilityName(
        from responsibility: LaundryDomain.LaundryResponsibility
    ) -> String {
        switch responsibility {
        case let .person(name), let .category(.custom(name)):
            name
        case .category:
            ""
        }
    }

    func routineTemplate(for routine: LaundryDomain.LaundryRoutine) -> RoutineTemplate {
        let kinds = routine.steps.map(\.kind)
        if kinds == [.wash, .dry, .putAway] { return .washDryPutAway }
        if kinds == [.wash, .hangDry, .putAway] { return .washHangDryPutAway }
        if kinds == [.wash, .dry] { return .washDry }
        return .custom
    }
}
