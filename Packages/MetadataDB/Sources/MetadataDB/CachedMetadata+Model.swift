import CoreData

extension CachedMetadata {
    static func makeModel() -> NSManagedObjectModel {
        let entity = NSEntityDescription()
        entity.name = CachedMetadata.entityName
        entity.managedObjectClassName = NSStringFromClass(CachedMetadata.self)

        let urlPath = makeAttribute(CachedMetadata.Key.urlPath, type: .stringAttributeType, optional: false)
        let title = makeAttribute(CachedMetadata.Key.title, type: .stringAttributeType, optional: true)
        let author = makeAttribute(CachedMetadata.Key.author, type: .stringAttributeType, optional: true)
        let game = makeAttribute(CachedMetadata.Key.game, type: .stringAttributeType, optional: true)
        let durationSeconds = makeAttribute(
            CachedMetadata.Key.durationSeconds,
            type: .doubleAttributeType,
            optional: true
        )

        entity.properties = [urlPath, title, author, game, durationSeconds]
        entity.uniquenessConstraints = [[CachedMetadata.Key.urlPath]]

        let urlPathIndex = NSFetchIndexElementDescription(
            property: urlPath,
            collationType: .binary
        )
        entity.indexes = [NSFetchIndexDescription(name: "byURLPath", elements: [urlPathIndex])]

        let model = NSManagedObjectModel()
        model.entities = [entity]
        return model
    }

    private static func makeAttribute(
        _ name: String,
        type: NSAttributeType,
        optional: Bool
    ) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = optional
        return attribute
    }
}
