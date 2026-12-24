/// Reads Base, whose warning comes after Pet's.
class Order {
  String? code;
  String? a;
  String? b;
}

typedef Owner = String;

typedef Address = String;

typedef Pet = String;

class Base {
  String? a;
  String? b;
}

sealed class Vehicle { // oneOf
  VehicleObject1,
  VehicleObject2,
}

class VehicleObject1 implements Vehicle {
  int? wheels;
}

class VehicleObject2 implements Vehicle {
  int? doors;
}

/// Its variants are warned of where Vehicle's and Car's are, in the order of what the warnings say.
sealed class Van { // oneOf
  VanObject1,
  VanObject2,
}

class VanObject1 implements Van {
  int? load;
  int? wheels;
}

class VanObject2 implements Van {
  int? load;
  int? doors;
}

sealed class Car { // oneOf
  CarObject1,
  CarObject2,
}

class CarObject1 implements Car {
  int? seats;
  int? wheels;
}

class CarObject2 implements Car {
  int? seats;
  int? doors;
}

// POST /orders
mutation createOrder: CreateOrderOperation -> CreateOrderResult {
  String? body; // application/json
  /// The responses are read after the request body, and contains after prefixItems. Their warnings are where the document has them.
  200 CreateOrderResult200: List<Object?> (application/json);
  unexpected CreateOrderResultUnexpected;
  other CreateOrderResultOther;
  future CreateOrderResultFuture;
  dataOrThrow: List<Object?>;
  dataOrNull: List<Object?>?;
}

// COPY /user_groups
mutation copyUserGroups3: CopyUserGroups3Operation -> CopyUserGroups3Result {
  /// ok
  204 CopyUserGroups3Result204;
  unexpected CopyUserGroups3ResultUnexpected;
  other CopyUserGroups3ResultOther;
  future CopyUserGroups3ResultFuture;
  dataOrThrow: void;
}

// COPY /user/groups
mutation copyUserGroups2: CopyUserGroups2Operation -> CopyUserGroups2Result {
  /// ok
  204 CopyUserGroups2Result204;
  unexpected CopyUserGroups2ResultUnexpected;
  other CopyUserGroups2ResultOther;
  future CopyUserGroups2ResultFuture;
  dataOrThrow: void;
}

// COPY /user-groups
mutation copyUserGroups: CopyUserGroupsOperation -> CopyUserGroupsResult {
  /// ok
  204 CopyUserGroupsResult204;
  unexpected CopyUserGroupsResultUnexpected;
  other CopyUserGroupsResultOther;
  future CopyUserGroupsResultFuture;
  dataOrThrow: void;
}
