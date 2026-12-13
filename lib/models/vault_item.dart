class VaultItem {
  final int? id;
  final String tipo;
  final String titolo;
  final String? email;
  final String? username;
  final String? password;
  final String? codice;
  final String? url;
  final String? immaginePath;
  final String? dataAcquisto;
  final String? dataScadenza;
  final String? noteExtra;
  final String? dataCreazione;
  final String? dataModifica;

  VaultItem({
    this.id,
    required this.tipo,
    required this.titolo,
    this.email,
    this.username,
    this.password,
    this.codice,
    this.url,
    this.immaginePath,
    this.dataAcquisto,
    this.dataScadenza,
    this.noteExtra,
    this.dataCreazione,
    this.dataModifica,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'tipo': tipo,
      'titolo': titolo,
      'email': email,
      'username': username,
      'password': password,
      'codice': codice,
      'url': url,
      'immagine_path': immaginePath,
      'data_acquisto': dataAcquisto,
      'data_scadenza': dataScadenza,
      'note_extra': noteExtra,
      'data_creazione': dataCreazione,
      'data_modifica': dataModifica,
    };
  }

  factory VaultItem.fromMap(Map<String, dynamic> map) {
    return VaultItem(
      id: map['id'] as int?,
      tipo: map['tipo'] as String,
      titolo: map['titolo'] as String,
      email: map['email'] as String?,
      username: map['username'] as String?,
      password: map['password'] as String?,
      codice: map['codice'] as String?,
      url: map['url'] as String?,
      immaginePath: map['immagine_path'] as String?,
      dataAcquisto: map['data_acquisto'] as String?,
      dataScadenza: map['data_scadenza'] as String?,
      noteExtra: map['note_extra'] as String?,
      dataCreazione: map['data_creazione'] as String?,
      dataModifica: map['data_modifica'] as String?,
    );
  }
}