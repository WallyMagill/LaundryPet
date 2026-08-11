import Foundation

nonisolated enum PersistenceCodec {
    private enum DateCodingKey: String, CodingKey {
        case version
        case timeIntervalSinceReferenceDate
    }

    private static let referenceDateEncodingVersion = 1

    static func encode<Value: Encodable>(_ value: Value) throws -> Data {
        let encoder = JSONEncoder()
        // Swift Foundation stores Date as a Double measured from its reference
        // date. Encoding that native value avoids a precision-changing epoch
        // conversion when an embedded phase Date is compared with a sibling
        // SwiftData Date column after restoration.
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.container(keyedBy: DateCodingKey.self)
            try container.encode(
                referenceDateEncodingVersion,
                forKey: .version
            )
            try container.encode(
                date.timeIntervalSinceReferenceDate,
                forKey: .timeIntervalSinceReferenceDate
            )
        }
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    static func decode<Value: Decodable>(
        _ type: Value.Type,
        from data: Data
    ) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            if let container = try? decoder.container(keyedBy: DateCodingKey.self) {
                let version = try container.decode(Int.self, forKey: .version)
                guard version == referenceDateEncodingVersion else {
                    throw DecodingError.dataCorruptedError(
                        forKey: .version,
                        in: container,
                        debugDescription: "Unsupported persisted Date encoding version \(version)"
                    )
                }
                let referenceSeconds = try container.decode(
                    Double.self,
                    forKey: .timeIntervalSinceReferenceDate
                )
                return Date(timeIntervalSinceReferenceDate: referenceSeconds)
            }

            let container = try decoder.singleValueContainer()
            let encodedValue = try container.decode(Double.self)
            // Compatibility: the immediately preceding format used numeric
            // epoch seconds, and earlier development builds used numeric epoch
            // milliseconds. All new values use the tagged reference-date form.
            let seconds = abs(encodedValue) > 100_000_000_000
                ? encodedValue / 1_000
                : encodedValue
            return Date(timeIntervalSince1970: seconds)
        }
        return try decoder.decode(type, from: data)
    }
}

extension PetRecord {
    convenience init(domain pet: LaundryDomain.Pet) throws {
        self.init(
            id: pet.id,
            name: pet.name,
            createdAt: pet.createdAt,
            careAnchorDate: pet.careAnchorDate,
            responsibilityData: try PersistenceCodec.encode(pet.responsibility),
            characterID: pet.characterID,
            defaultRoutineID: pet.defaultRoutineID,
            activeCycleID: pet.activeCycleID,
            lastCompletedAt: pet.lastCompletedAt,
            completedCycleCount: pet.completedCycleCount,
            currentStreak: pet.currentStreak,
            longestStreak: pet.longestStreak
        )
    }

    func domainValue() throws -> LaundryDomain.Pet {
        do {
            let responsibility = try PersistenceCodec.decode(
                LaundryDomain.LaundryResponsibility.self,
                from: responsibilityData
            )
            return try LaundryDomain.Pet(
                id: id,
                name: name,
                createdAt: createdAt,
                careAnchorDate: careAnchorDate,
                responsibility: responsibility,
                characterID: characterID,
                defaultRoutineID: defaultRoutineID,
                activeCycleID: activeCycleID,
                lastCompletedAt: lastCompletedAt,
                completedCycleCount: completedCycleCount,
                currentStreak: currentStreak,
                longestStreak: longestStreak
            )
        } catch let error as LaundryDomain.Error {
            throw LaundryDomain.Error.corruptedPersistence(
                "Pet \(id): \(error.localizedDescription)"
            )
        } catch {
            throw LaundryDomain.Error.corruptedPersistence("Pet \(id): \(error.localizedDescription)")
        }
    }

    func applyUserEditableValues(from pet: LaundryDomain.Pet) throws {
        name = pet.name
        careAnchorDate = pet.careAnchorDate
        responsibilityData = try PersistenceCodec.encode(pet.responsibility)
        characterID = pet.characterID
        defaultRoutineID = pet.defaultRoutineID
    }
}

extension RoutineRecord {
    convenience init(
        domain routine: LaundryDomain.LaundryRoutine,
        petID: UUID,
        now: Date
    ) throws {
        self.init(
            id: routine.id,
            petID: petID,
            name: routine.name,
            recurrenceData: try PersistenceCodec.encode(routine.recurrence),
            stepsData: try PersistenceCodec.encode(routine.steps),
            createdAt: now,
            updatedAt: now
        )
    }

    func domainValue() throws -> LaundryDomain.LaundryRoutine {
        do {
            let recurrence = try PersistenceCodec.decode(
                LaundryDomain.RecurrenceRule.self,
                from: recurrenceData
            )
            let steps = try PersistenceCodec.decode(
                [LaundryDomain.RoutineStep].self,
                from: stepsData
            )
            return try LaundryDomain.LaundryRoutine(
                id: id,
                name: name,
                steps: steps,
                recurrence: recurrence
            )
        } catch let error as LaundryDomain.Error {
            throw LaundryDomain.Error.corruptedPersistence(
                "Routine \(id): \(error.localizedDescription)"
            )
        } catch {
            throw LaundryDomain.Error.corruptedPersistence("Routine \(id): \(error.localizedDescription)")
        }
    }

    func apply(domain routine: LaundryDomain.LaundryRoutine, now: Date) throws {
        name = routine.name
        recurrenceData = try PersistenceCodec.encode(routine.recurrence)
        stepsData = try PersistenceCodec.encode(routine.steps)
        updatedAt = now
    }
}

extension CycleRecord {
    convenience init(domain cycle: LaundryDomain.LaundryCycle) throws {
        self.init(
            id: cycle.id,
            petID: cycle.petID,
            routineSnapshotData: try PersistenceCodec.encode(cycle.routineSnapshot),
            statusRawValue: cycle.status.rawValue,
            phaseData: try cycle.phase.map(PersistenceCodec.encode),
            revision: cycle.revision,
            lastEventSequence: cycle.lastEventSequence,
            startedAt: cycle.startedAt,
            updatedAt: cycle.updatedAt,
            completedAt: cycle.completedAt,
            cancelledAt: cycle.cancelledAt,
            cancellationReason: cycle.cancellationReason
        )
    }

    func domainValue() throws -> LaundryDomain.LaundryCycle {
        do {
            guard let status = LaundryDomain.CycleStatus(rawValue: statusRawValue) else {
                throw LaundryDomain.Error.corruptedPersistence("Cycle \(id) has an unknown status")
            }
            let snapshot = try PersistenceCodec.decode(
                LaundryDomain.RoutineSnapshot.self,
                from: routineSnapshotData
            )
            let phase = try phaseData.map {
                try PersistenceCodec.decode(LaundryDomain.CyclePhase.self, from: $0)
            }
            return try LaundryDomain.LaundryCycle(
                id: id,
                petID: petID,
                routineSnapshot: snapshot,
                status: status,
                phase: phase,
                revision: revision,
                lastEventSequence: lastEventSequence,
                startedAt: startedAt,
                updatedAt: updatedAt,
                completedAt: completedAt,
                cancelledAt: cancelledAt,
                cancellationReason: cancellationReason
            )
        } catch let error as LaundryDomain.Error {
            throw LaundryDomain.Error.corruptedPersistence(
                "Cycle \(id): \(error.localizedDescription)"
            )
        } catch {
            throw LaundryDomain.Error.corruptedPersistence("Cycle \(id): \(error.localizedDescription)")
        }
    }

    func apply(domain cycle: LaundryDomain.LaundryCycle) throws {
        petID = cycle.petID
        routineSnapshotData = try PersistenceCodec.encode(cycle.routineSnapshot)
        statusRawValue = cycle.status.rawValue
        phaseData = try cycle.phase.map(PersistenceCodec.encode)
        revision = cycle.revision
        lastEventSequence = cycle.lastEventSequence
        startedAt = cycle.startedAt
        updatedAt = cycle.updatedAt
        completedAt = cycle.completedAt
        cancelledAt = cycle.cancelledAt
        cancellationReason = cycle.cancellationReason
    }
}

extension CycleEventRecord {
    convenience init(domain event: LaundryDomain.CycleEvent) {
        self.init(
            id: event.id,
            cycleID: event.cycleID,
            petID: event.petID,
            kindRawValue: event.kind.rawValue,
            sequence: event.sequence,
            occurredAt: event.occurredAt,
            stepIndex: event.stepIndex,
            addedTime: event.addedTime,
            note: event.note
        )
    }

    func domainValue() throws -> LaundryDomain.CycleEvent {
        guard let kind = LaundryDomain.CycleEventKind(rawValue: kindRawValue) else {
            throw LaundryDomain.Error.corruptedPersistence("Event \(id) has an unknown kind")
        }
        guard sequence > 0 else {
            throw LaundryDomain.Error.corruptedPersistence("Event \(id) has an invalid sequence")
        }
        let expectedSequenceKey = "\(cycleID.uuidString.lowercased()):\(sequence)"
        guard sequenceKey == expectedSequenceKey else {
            throw LaundryDomain.Error.corruptedPersistence("Event \(id) has an invalid sequence key")
        }
        return LaundryDomain.CycleEvent(
            id: id,
            cycleID: cycleID,
            petID: petID,
            kind: kind,
            sequence: sequence,
            occurredAt: occurredAt,
            stepIndex: stepIndex,
            addedTime: addedTime,
            note: note
        )
    }
}
