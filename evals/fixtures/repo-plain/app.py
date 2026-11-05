def list_notes(store):
    return sorted(store, key=lambda note: note["created"])
