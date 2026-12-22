/// Objects told apart by the keys each requires: that none is another's is seen without trying every combination of those keys, however many there are.
sealed class Event { // oneOf
  OrderPlaced,
  OrderCancelled,
  PaymentReceived,
  PaymentFailed,
  ParcelShipped,
  ParcelDelivered,
  ParcelReturned,
  RefundIssued,
  ReviewPosted,
  StockChanged,
  PriceChanged,
  CustomerMoved,
}

class OrderPlaced implements Event {
  required String order;
  required String placedAt;
  required int total;
}

class OrderCancelled implements Event {
  required String order;
  required String cancelledAt;
  required String cancelledBy;
}

class PaymentReceived implements Event {
  required String payment;
  required String receivedAt;
  required int amount;
}

class PaymentFailed implements Event {
  required String payment;
  required String failedAt;
  required String failure;
}

class ParcelShipped implements Event {
  required String parcel;
  required String shippedAt;
  required String carrier;
}

class ParcelDelivered implements Event {
  required String parcel;
  required String deliveredAt;
  required String signedBy;
}

class ParcelReturned implements Event {
  required String parcel;
  required String returnedAt;
  required String damage;
}

class RefundIssued implements Event {
  required String refund;
  required String issuedAt;
  required int refunded;
}

class ReviewPosted implements Event {
  required String review;
  required String postedAt;
  required int stars;
}

class StockChanged implements Event {
  required String product;
  required String countedAt;
  required int stock;
}

class PriceChanged implements Event {
  required String product;
  required String pricedAt;
  required int price;
}

class CustomerMoved implements Event {
  required String customer;
  required String movedAt;
  required String address;
}
