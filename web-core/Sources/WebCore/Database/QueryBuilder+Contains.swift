import Fluent
import Foundation

public extension QueryBuilder {

    /// Keeps the rows whose `field` contains `term`, ignoring case. The term is sent as a value,
    /// and `%`, `_` and `\` in it stand for themselves.
    @discardableResult
    func filter<Field>(_ field: KeyPath<Model, Field>, contains term: String) -> Self
    where Field: QueryableProperty, Field.Model == Model {
        filter(Model.self, field, contains: term)
    }

    @discardableResult
    func filter<Joined, Field>(_ joined: Joined.Type, _ field: KeyPath<Joined, Field>, contains term: String) -> Self
    where Joined: Schema, Field: QueryableProperty, Field.Model == Joined {
        let escaped = ["\\", "%", "_"].reduce(term) { $0.replacingOccurrences(of: $1, with: "\\\($1)") }
        return filter(
            .extendedPath(Joined.path(for: field), schema: Joined.schemaOrAlias, space: Joined.spaceIfNotAliased),
            .custom("ILIKE"),
            .bind("%\(escaped)%")
        )
    }
}
