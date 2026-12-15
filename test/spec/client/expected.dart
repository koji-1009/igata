class Item {
  required String name;
}

class Thing {
  required int id;
}

class Problem {
  required String title;
}

sealed class ReplaceItemBody { // oneOf
  ReplaceItemBodyJson(Item),
  ReplaceItemBodyText(String),
}

class UploadImageRequest {
  required IgataBinaryContent file;
  String? caption;
}

class ListOrgItemsFilter {
  String? q;
}

enum ListOrgItemsXVersion {
  $1('1'),
  $2('2'),
}

class SubmitFormRequest {
  required String q;
}

// PUT /items
mutation replaceItem: ReplaceItemOperation -> ReplaceItemResult {
  ReplaceItemBody? body; // application/json, text/plain
  /// replaced
  204 ReplaceItemResult204;
  unexpected ReplaceItemResultUnexpected;
  other ReplaceItemResultOther;
  future ReplaceItemResultFuture;
  dataOrThrow: void;
}

// POST /items
mutation createItem: CreateItemOperation -> CreateItemResult {
  required Item body; // application/json
  /// created
  201 CreateItemResult201: Item (application/json);
  unexpected CreateItemResultUnexpected;
  other CreateItemResultOther;
  future CreateItemResultFuture;
  dataOrThrow: Item;
  dataOrNull: Item?;
}

// PUT /items/{id}/image
mutation uploadImage: UploadImageOperation -> UploadImageResult {
  required String id; // path
  required UploadImageRequest body; // multipart/form-data
  /// uploaded
  204 UploadImageResult204;
  unexpected UploadImageResultUnexpected;
  other UploadImageResultOther;
  future UploadImageResultFuture;
  dataOrThrow: void;
}

// GET /orgs/{org}/items
query listOrgItems: ListOrgItemsOperation -> ListOrgItemsResult {
  required String org; // path
  required int limit; // query
  required ListOrgItemsXVersion xVersion; // header 'x-version'
  String? xTrace; // header 'x-trace'
  List<String>? tags; // query
  ListOrgItemsFilter? filter; // query
  /// ok
  200 ListOrgItemsResult200: List<Item> (application/json);
  unexpected ListOrgItemsResultUnexpected;
  other ListOrgItemsResultOther;
  future ListOrgItemsResultFuture;
  dataOrThrow: List<Item>;
  dataOrNull: List<Item>?;
}

// POST /orgs/{org}/items
mutation importOrgItems: ImportOrgItemsOperation -> ImportOrgItemsResult {
  required String org; // path
  String? xTrace; // header 'x-trace'
  bool? dryRun; // query 'dry-run'
  /// accepted
  202 ImportOrgItemsResult202;
  unexpected ImportOrgItemsResultUnexpected;
  other ImportOrgItemsResultOther;
  future ImportOrgItemsResultFuture;
  dataOrThrow: void;
}

// POST /forms
mutation submitForm: SubmitFormOperation -> SubmitFormResult {
  required SubmitFormRequest body; // application/x-www-form-urlencoded
  /// submitted
  204 SubmitFormResult204;
  unexpected SubmitFormResultUnexpected;
  other SubmitFormResultOther;
  future SubmitFormResultFuture;
  dataOrThrow: void;
}

// GET /files/{name}
query getFile: GetFileOperation -> GetFileResult {
  required String name; // path
  /// the file
  200 GetFileResult200: Uint8List (application/octet-stream);
  unexpected GetFileResultUnexpected;
  other GetFileResultOther;
  future GetFileResultFuture;
  dataOrThrow: Uint8List;
  dataOrNull: Uint8List?;
}

// PUT /files/{name}
mutation putFile: PutFileOperation -> PutFileResult {
  required String name; // path
  required IgataBinaryContent body; // application/octet-stream
  /// stored
  204 PutFileResult204;
  unexpected PutFileResultUnexpected;
  other PutFileResultOther;
  future PutFileResultFuture;
  dataOrThrow: void;
}

// GET /events
query streamEvents: StreamEventsOperation -> StreamEventsResult {
  /// events
  200 StreamEventsResult200: Stream<IgataServerSentEvent> (text/event-stream);
  unexpected StreamEventsResultUnexpected;
  other StreamEventsResultOther;
  future StreamEventsResultFuture;
  dataOrThrow: Stream<IgataServerSentEvent>;
  dataOrNull: Stream<IgataServerSentEvent>?;
}

// GET /things/{id}
query getThing: GetThingOperation -> GetThingResult {
  required int id; // path
  /// ok
  200 GetThingResult200: Thing (application/json);
  /// other success
  2XX GetThingResult2XX: String (text/plain);
  /// missing
  404 GetThingResult404: Problem (application/json);
  /// client error
  4XX GetThingResult4XX: Problem (application/problem+json);
  unexpected GetThingResultUnexpected; // 204, 205
  other GetThingResultOther;
  future GetThingResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}

// DELETE /things/{id}
mutation deleteThing: DeleteThingOperation -> DeleteThingResult {
  required int id; // path
  /// deleted
  204 DeleteThingResult204;
  /// error
  default DeleteThingResultDefault: Problem (application/json);
  unexpected DeleteThingResultUnexpected; // 205, 304
  other DeleteThingResultOther;
  future DeleteThingResultFuture;
  dataOrThrow: void;
}

// HEAD /things/{id}
query headThing: HeadThingOperation -> HeadThingResult {
  required int id; // path
  /// exists
  200 HeadThingResult200;
  unexpected HeadThingResultUnexpected;
  other HeadThingResultOther;
  future HeadThingResultFuture;
  dataOrThrow: void;
}
