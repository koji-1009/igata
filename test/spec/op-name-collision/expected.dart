/// Named after method and path as /user-groups is: the first by method and path as written keeps the name, wherever it is.
// GET /user_groups
query getUserGroups2: GetUserGroups2Operation -> GetUserGroups2Result {
  /// ok
  204 GetUserGroups2Result204;
  unexpected GetUserGroups2ResultUnexpected;
  other GetUserGroups2ResultOther;
  future GetUserGroups2ResultFuture;
  dataOrThrow: void;
}

// GET /user-groups
query getUserGroups: GetUserGroupsOperation -> GetUserGroupsResult {
  /// ok
  204 GetUserGroupsResult204;
  unexpected GetUserGroupsResultUnexpected;
  other GetUserGroupsResultOther;
  future GetUserGroupsResultFuture;
  dataOrThrow: void;
}

/// operationIds that are one name in camelCase.
// GET /things
query listItems2: ListItems2Operation -> ListItems2Result {
  /// ok
  204 ListItems2Result204;
  unexpected ListItems2ResultUnexpected;
  other ListItems2ResultOther;
  future ListItems2ResultFuture;
  dataOrThrow: void;
}

// GET /items
query listItems: ListItemsOperation -> ListItemsResult {
  /// ok
  204 ListItemsResult204;
  unexpected ListItemsResultUnexpected;
  other ListItemsResultOther;
  future ListItemsResultFuture;
  dataOrThrow: void;
}
