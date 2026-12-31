import Fluent
import FluentSQL

public extension QueryBuilder {

    /// Keeps the rows whose `field` contains `term`, ignoring case and accents: "sziv" finds "Szív"
    /// and the other way around. The term is sent as a value, and no character in it is a wildcard.
    ///
    /// Needs the `unaccent` Postgres extension, see `EnableUnaccent`.
    @discardableResult
    func filter<Field>(_ field: KeyPath<Model, Field>, contains term: String) -> Self
    where Field: QueryableProperty, Field.Model == Model {
        filter(Model.self, field, contains: term)
    }

    @discardableResult
    func filter<Joined, Field>(_ joined: Joined.Type, _ field: KeyPath<Joined, Field>, contains term: String) -> Self
    where Joined: Schema, Field: QueryableProperty, Field.Model == Joined {
        let column = SQLColumn(
            SQLIdentifier(Joined.path(for: field)[0].description),
            table: SQLQualifiedTable(Joined.schemaOrAlias, space: Joined.spaceIfNotAliased)
        )
        // `normalize` composes letters typed as a base letter and a separate accent, which `unaccent` expects.
        return filter(.sql(embed: """
            strpos(lower(unaccent(normalize(\(column)))), lower(unaccent(normalize(\(bind: term))))) > 0
            """))
    }
}
