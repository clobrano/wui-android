/// Data passed to TaskFormScreen when a URL is shared into the app.
class SharedTaskData {
  final String? description;  // e.g. "[6m] Article Title"
  final String? project;      // e.g. "readitlater.short"
  final String annotation;    // e.g. "LINK: https://..."

  const SharedTaskData({
    this.description,
    this.project,
    required this.annotation,
  });
}
