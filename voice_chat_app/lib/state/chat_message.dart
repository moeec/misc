/// One line of the conversation transcript.
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.fromUser,
    required this.isFinal,
    DateTime? timestamp,
    this.liked = false,
  }) : timestamp = timestamp ?? DateTime.now();

  final String id;
  final String text;
  final bool fromUser;

  /// `false` while the server is still refining this line (partial transcript).
  final bool isFinal;
  final DateTime timestamp;
  final bool liked;

  ChatMessage copyWith({String? text, bool? isFinal, bool? liked}) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      fromUser: fromUser,
      isFinal: isFinal ?? this.isFinal,
      timestamp: timestamp,
      liked: liked ?? this.liked,
    );
  }
}
