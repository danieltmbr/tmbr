import Foundation
import WebCore
import TmbrCore

extension Commands {
    var notes: Commands.Notes.Type { Commands.Notes.self }
}

extension Commands {
    struct Notes: CommandCollection, Sendable {

        let grouped: CommandFactory<GroupedNotesInput, [PreviewID: [Note]]>

        let batchCreate: CommandFactory<BatchCreateNoteInput, [Note]>

        let create: CommandFactory<CreateNoteInput, Note>

        let delete: CommandFactory<NoteID, Void>

        let edit: CommandFactory<EditNoteInput, Note>

        let fetch: CommandFactory<NoteID, Note>

        let fetchByAttachment: CommandFactory<PreviewID, [Note]>

        let query: CommandFactory<QueryNotesInput, [Note]>

        let search: CommandFactory<SearchNotesInput, [Note]>

        let sync: CommandFactory<SyncNotesInput, [Note]>

        init(
            grouped: CommandFactory<GroupedNotesInput, [PreviewID: [Note]]> = .groupedNotes,
            batchCreate: CommandFactory<BatchCreateNoteInput, [Note]> = .createNotes,
            create: CommandFactory<CreateNoteInput, Note> = .createNote,
            delete: CommandFactory<NoteID, Void> = .delete(\.notes, permission: \.delete),
            edit: CommandFactory<EditNoteInput, Note> = .editNote,
            fetch: CommandFactory<NoteID, Note> = .fetchNote,
            fetchByAttachment: CommandFactory<PreviewID, [Note]> = .fetchNotesByAttachment,
            query: CommandFactory<QueryNotesInput, [Note]> = .queryNotes,
            search: CommandFactory<SearchNotesInput, [Note]> = .searchNote,
            sync: CommandFactory<SyncNotesInput, [Note]> = .syncNotes
        ) {
            self.grouped = grouped
            self.batchCreate = batchCreate
            self.create = create
            self.delete = delete
            self.edit = edit
            self.fetch = fetch
            self.fetchByAttachment = fetchByAttachment
            self.query = query
            self.search = search
            self.sync = sync
        }
    }
}
