/// Data passed to TaskFormScreen when a URL is shared into the app.
class SharedTaskData {
  final String? description;   // e.g. "[6m] Article Title"
  final String? project;       // e.g. "readitlater.short"
  final String? url;           // appended as URL:<url> in the raw task string
  final String? annotation;    // added via `task annotate` after creation
  final bool previewFailed;    // true when automatic link preview couldn't be fetched

  const SharedTaskData({
    this.description,
    this.project,
    this.url,
    this.annotation,
    this.previewFailed = false,
  });
}
