class Strings {
  static const appTitle = 'Bookshelf';
  static const library = 'Bibliothèque';
  static const statistics = 'Statistiques';
  static const settings = 'Réglages';
  static const addBook = 'Ajouter un livre';
  static const searchBooks = 'Rechercher un livre';
  static const emptyLibrary = 'Votre bibliothèque est encore vide.';
  static const noSearchResults = 'Aucun livre trouvé.';
  static const title = 'Titre';
  static const titleRequired = 'Le titre est obligatoire.';
  static const authors = 'Auteurs';
  static const addAuthor = 'Ajouter un auteur';
  static const genres = 'Genres';
  static const addGenre = 'Ajouter un genre';
  static const isbn = 'ISBN';
  static const invalidIsbn =
      'Cet ISBN est invalide. Vérifiez les chiffres saisis.';
  static const duplicateIsbnTitle = 'ISBN déjà présent';
  static String duplicateIsbnConfirmation(String isbn) =>
      'Un livre avec l’ISBN $isbn existe déjà. Voulez-vous l’ajouter quand même ?';
  static const cancel = 'Annuler';
  static const addAnyway = 'Ajouter quand même';
  static const publisher = 'Éditeur';
  static const pageCount = 'Nombre de pages';
  static const invalidPageCount = 'Saisissez un nombre de pages valide.';
  static const language = 'Langue';
  static const summary = 'Résumé';
  static const purchase = 'Achat';
  static const choosePurchaseDate = 'Choisir une date';
  static const purchaseDate = 'Date d’achat';
  static const price = 'Prix';
  static const purchasePlace = 'Lieu d’achat';
  static const invalidPrice = 'Saisissez un prix valide (ex. 12,50).';
  static const negativePrice = 'Le prix ne peut pas être négatif.';
  static const saveBook = 'Enregistrer';
  static const saveFailed = 'Impossible d’enregistrer le livre.';
  static const loadingFailed = 'Impossible de charger la bibliothèque.';
  static const loading = 'Chargement…';
  static const datePickerHelp = 'Date d’achat';
  static const confirm = 'Confirmer';
  static const remove = 'Supprimer';
  static const addBookTitle = 'Nouveau livre';
}
