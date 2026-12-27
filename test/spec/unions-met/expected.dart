sealed class Payment implements PaidOrFree, PaidOrGiven { // oneOf
  PaymentObject1,
  PaymentObject2,
}

class PaymentObject1 implements Payment {
  required String card;
}

class PaymentObject2 implements Payment {
  required String iban;
}

sealed class Dated { // oneOf
  DatedObject1,
  DatedObject2,
}

class DatedObject1 implements Dated {
  required String date;
  required String card;
}

class DatedObject2 implements Dated {
  required String date;
  required String iban;
}

sealed class Noted { // oneOf
  NotedObject1,
  NotedObject2,
}

class NotedObject1 implements Noted {
  String? note;
  required String card;
}

class NotedObject2 implements Noted {
  String? note;
  required String iban;
}

/// One oneOf reached twice is met member by member.
sealed class Booking { // oneOf
  BookingObject1,
  BookingObject2,
}

class BookingObject1 implements Booking {
  required String date;
  required String card;
  String? note;
}

class BookingObject2 implements Booking {
  required String date;
  required String iban;
  String? note;
}

class Card implements Means {
  String? number;
  String? note;
}

class Bank implements Means {
  String? iban;
  String? note;
}

sealed class Means { // anyOf
  Card,
  Bank,
}

/// Min properties: `1`
typedef Filled = Means;

/// So is one anyOf.
///
/// Max properties: `5`
sealed class NotedMeans { // anyOf
  NotedMeansObject1,
  NotedMeansObject2,
}

class NotedMeansObject1 implements NotedMeans {
  String? number;
  required String note;
}

class NotedMeansObject2 implements NotedMeans {
  String? iban;
  required String note;
}

sealed class Delivery { // oneOf
  DeliveryObject1,
  DeliveryObject2,
}

class DeliveryObject1 implements Delivery {
  required String address;
}

class DeliveryObject2 implements Delivery {
  required String locker;
}

sealed class Order { // oneOf
  OrderObject1,
  OrderObject2,
  OrderObject3,
  OrderObject4,
}

class OrderObject1 implements Order {
  required String address;
  required String card;
}

class OrderObject2 implements Order {
  required String address;
  required String iban;
}

class OrderObject3 implements Order {
  required String locker;
  required String card;
}

class OrderObject4 implements Order {
  required String locker;
  required String iban;
}

/// So where one of them is met with another union.
sealed class PaidOrder { // oneOf
  PaidOrderObject1,
  PaidOrderObject2,
  PaidOrderObject3,
  PaidOrderObject4,
}

class PaidOrderObject1 implements PaidOrder {
  required String address;
  required String card;
  String? note;
}

class PaidOrderObject2 implements PaidOrder {
  required String address;
  required String iban;
  String? note;
}

class PaidOrderObject3 implements PaidOrder {
  required String locker;
  required String card;
  String? note;
}

class PaidOrderObject4 implements PaidOrder {
  required String locker;
  required String iban;
  String? note;
}

/// The keys that tell the members of a oneOf apart do so beside an anyOf, too.
sealed class Contact { // anyOf
  ContactObject1,
  ContactObject2,
  ContactObject3,
}

class ContactObject1 implements Contact {
  required String phone;
  required String city;
  String? zip;
  absent 'email';
}

class ContactObject2 implements Contact {
  required String phone;
  String? city;
  required String zip;
  absent 'email';
}

class ContactObject3 implements Contact {
  required String email;
  required String city;
  String? zip;
  absent 'phone';
}

sealed class PaidOrFree { // oneOf
  Payment,
  PaidOrFreeObject2,
}

class PaidOrFreeObject2 implements PaidOrFree {
  required bool free;
}

/// So where a member is that oneOf.
sealed class DatedPaidOrFree { // oneOf
  DatedPaidOrFreeObject1,
  DatedPaidOrFreeObject2,
  DatedPaidOrFreeObject3,
  DatedPaidOrFreeObject4,
}

class DatedPaidOrFreeObject1 implements DatedPaidOrFree {
  required String card;
  required String date;
}

class DatedPaidOrFreeObject2 implements DatedPaidOrFree {
  required String iban;
  required String date;
}

class DatedPaidOrFreeObject3 implements DatedPaidOrFree {
  required bool free;
  required String date;
  required String card;
}

class DatedPaidOrFreeObject4 implements DatedPaidOrFree {
  required bool free;
  required String date;
  required String iban;
}

class Circle {
  String get kind => 'circle';
  required num radius;
}

class Square {
  String get kind => 'square';
  required num side;
}

/// And so where a member of the anyOf is a union.
sealed class Figure { // anyOf
  FigureObject1,
  FigureObject2,
  FigureObject3,
  FigureObject4,
}

sealed class FigureObject1 implements Figure { // oneOf
  FigureObject1Object1,
  FigureObject1Object2,
}

class FigureObject1Object1 implements FigureObject1 {
  required String color;
  String get kind => 'circle';
  required num radius;
  absent 'image';
}

class FigureObject1Object2 implements FigureObject1 {
  required String color;
  String get kind => 'square';
  required num side;
  absent 'image';
}

class FigureObject2 implements Figure {
  required String color;
  required String text;
  absent 'image';
}

sealed class FigureObject3 implements Figure { // oneOf
  FigureObject3Object1,
  FigureObject3Object2,
}

class FigureObject3Object1 implements FigureObject3 {
  required String image;
  String get kind => 'circle';
  required num radius;
  absent 'color';
}

class FigureObject3Object2 implements FigureObject3 {
  required String image;
  String get kind => 'square';
  required num side;
  absent 'color';
}

class FigureObject4 implements Figure {
  required String image;
  required String text;
  absent 'color';
}

/// A union that is a member beside those told apart by their keys keeps its declaration.
sealed class PaidOrGiven { // oneOf
  PaidOrGivenObject1,
  PaidOrGivenObject2,
  Payment,
}

class PaidOrGivenObject1 implements PaidOrGiven {
  required Object? coupon;
  absent 'gift';
}

class PaidOrGivenObject2 implements PaidOrGiven {
  required Object? gift;
  absent 'coupon';
}
