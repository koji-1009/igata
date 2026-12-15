class DeleteThingsResponseDefault {
  String? message;
}

// DELETE /things
mutation deleteThings: DeleteThingsOperation -> DeleteThingsResult {
  /// deleted
  204 DeleteThingsResult204;
  /// error
  default DeleteThingsResultDefault: DeleteThingsResponseDefault (application/json);
  unexpected DeleteThingsResultUnexpected; // 205, 304
  other DeleteThingsResultOther;
  future DeleteThingsResultFuture;
  dataOrThrow: void;
}
