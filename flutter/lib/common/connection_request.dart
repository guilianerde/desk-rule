bool canRequestConnection({
  required String peerId,
  required bool isFileTransfer,
  required bool isViewCamera,
  required bool isTerminal,
  required bool isTcpTunneling,
  required bool isRdp,
}) {
  if (peerId.trim().isEmpty) return false;
  final selectedTypes = [
    isFileTransfer,
    isViewCamera,
    isTerminal,
    isTcpTunneling,
    isRdp,
  ].where((selected) => selected).length;
  return selectedTypes <= 1;
}
