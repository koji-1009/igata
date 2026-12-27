class Order {
  String? country;
  OrderAddress? address;
  OrderPlace? place;
}

class OrderAddress {
  String? city;
  IgataOmittable<Object?> zip;
}

class OrderPlace {
  String? city;
  IgataOmittable<Object?> zip;
}

class Place {
  String? city;
}

/// What is inherited has the classes of Order.
class Paid {
  bool? paid;
  String? country;
  OrderAddress? address;
  OrderPlace? place;
}

/// The address is the same in both views.
class Receipt {
  String? id;
  String? country;
  ReceiptAddress? address;
}

class ReceiptAddress {
  String? city;
  IgataOmittable<Object?> zip;
}

/// The address is the same in both views.
class ReceiptInput {
  String? country;
  ReceiptAddress? address;
}

/// The address differs.
class Invoice {
  String? country;
  InvoiceAddress? address;
}

class InvoiceAddress {
  String? id;
  String? city;
  IgataOmittable<Object?> zip;
}

/// The address differs.
class InvoiceInput {
  String? country;
  InvoiceAddressInput? address;
}

class InvoiceAddressInput {
  String? city;
  IgataOmittable<Object?> zip;
}

/// Each level declares the fields of the next.
class Category {
  String? kind;
  CategoryChild? child;
}

class CategoryChild {
  String? kind;
  CategoryChildChild? child;
  IgataOmittable<Object?> more;
}

class CategoryChildChild {
  String? kind;
  CategoryChildChild? child;
  IgataOmittable<Object?> more;
}

class Leaf {
  String? more;
  Category? child;
}

/// Both ends are one schema that declares the fields of one other.
class Parcel {
  String? kind;
  ParcelFrom? from;
  ParcelFrom? to;
}

class ParcelFrom {
  String? city;
  IgataOmittable<Object?> country;
}

class Abroad {
  String? country;
}

/// Closed to its keys, not to those of its place.
class Closed {
  String? country;
  ClosedPlace? place;
  closed;
}

class ClosedPlace {
  String? city;
  IgataOmittable<Object?> zip;
}

// POST /receipts
mutation postReceipts: PostReceiptsOperation -> PostReceiptsResult {
  required ReceiptInput body; // application/json
  /// OK
  200 PostReceiptsResult200: Receipt (application/json);
  unexpected PostReceiptsResultUnexpected;
  other PostReceiptsResultOther;
  future PostReceiptsResultFuture;
  dataOrThrow: Receipt;
  dataOrNull: Receipt?;
}

// POST /invoices
mutation postInvoices: PostInvoicesOperation -> PostInvoicesResult {
  required InvoiceInput body; // application/json
  /// OK
  200 PostInvoicesResult200: Invoice (application/json);
  unexpected PostInvoicesResultUnexpected;
  other PostInvoicesResultOther;
  future PostInvoicesResultFuture;
  dataOrThrow: Invoice;
  dataOrNull: Invoice?;
}
