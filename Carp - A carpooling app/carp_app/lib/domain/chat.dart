import 'offer.dart';
import 'ride.dart';

/// One message in the chat with the booking agent.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isMine,
    required this.text,
    this.choices = const [],
    this.offers = const [],
    this.ride,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as int,
        isMine: json['sender'] == 'rider',
        text: json['text'] as String,
        choices: [for (final choice in json['choices'] as List<dynamic>) choice as String],
        offers: [
          for (final offer in json['offers'] as List<dynamic>? ?? const []) Offer.fromJson(offer as Map<String, dynamic>),
        ],
        ride: json['ride'] == null ? null : Ride.fromJson(json['ride'] as Map<String, dynamic>),
      );

  final int id;
  final bool isMine;
  final String text;

  /// Quick answers, for example "8:00 AM" and "8:00 PM".
  final List<String> choices;

  /// Rides that drivers offer nearby. The first choices take them, in the same order.
  final List<Offer> offers;

  /// The ride that this message booked or cancelled, as it is now in the database.
  final Ride? ride;
}

class Chat {
  const Chat({required this.isAvailable, required this.messages});

  /// False when the AI on the PC is off.
  final bool isAvailable;
  final List<ChatMessage> messages;
}
