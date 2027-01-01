import '../domain/partial_date.dart';

class Strings {
  static const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  static String formatDate(DateTime date) =>
      '${date.day} ${months[date.month - 1]} ${date.year}';

  static String formatPartialDate(PartialDate? date) {
    if (date == null) {
      return unknownDate;
    }
    return switch (date.precision) {
      PartialDatePrecision.day => formatDate(date.storedDate),
      PartialDatePrecision.month => '${months[date.month! - 1]} ${date.year}',
      PartialDatePrecision.year => date.year.toString(),
    };
  }

  static String formatRating(int halfStars) =>
      halfStars.isEven ? '${halfStars ~/ 2}' : '${halfStars ~/ 2},5';

  static String ratingAccessibility(int halfStars) =>
      '${formatRating(halfStars)} sur 5';

  static const appTitle = 'Bookshelf';
  static const library = 'Bibliothèque';
  static const statistics = 'Statistiques';
  static const settings = 'Réglages';
  static const backupTitle = 'Sauvegarde';
  static const backupExport = 'Exporter la bibliothèque';
  static const backupExportWarningTitle = 'Exporter la bibliothèque ?';
  static const backupExportWarning =
      'Le fichier contiendra des données personnelles, dont les noms des '
      'personnes à qui tu prêtes des livres. Il ne sera pas chiffré. '
      'Conserve-le dans un endroit sûr.';
  static const backupExportSuccessTitle = 'Sauvegarde enregistrée';
  static String backupExportSuccess(int count) =>
      '$count ${count == 1 ? 'livre exporté' : 'livres exportés'}. '
      'Vérifie que le fichier enregistré '
      'est bien présent avant de quitter.';
  static String backupSuggestedName(DateTime date) =>
      'bookshelf-sauvegarde-${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}.json';
  static const backupVerify = 'Vérifier un fichier de sauvegarde';
  static const backupRestore = 'Restaurer une sauvegarde';
  static const backupPreviewTitle = 'Aperçu de la sauvegarde';
  static const backupExportedAt = 'Date de création';
  static const backupAppVersion = 'Version de Bookshelf';
  static const backupFormatVersion = 'Version du format';
  static const backupWorks = 'Livres';
  static const backupCopies = 'Exemplaires';
  static const backupReadings = 'Lectures';
  static const backupLoans = 'Prêts et emprunts';
  static const backupCollections = 'Collections';
  static const backupWarnings = 'Avertissements';
  static const backupConfirmTitle = 'Remplacer la bibliothèque ?';
  static String backupConfirmMessage(int current, int incoming) =>
      'Cette opération remplacera les $current livres actuels par les '
      '$incoming livres de la sauvegarde. Une sauvegarde de sécurité sera '
      'créée avant le remplacement.';
  static const backupReplace = 'Remplacer ma bibliothèque';
  static const backupRestoreSuccess = 'Bibliothèque restaurée.';
  static const backupRestoreSuccessNetworkDisabled =
      'Bibliothèque restaurée. La recherche en ligne a été désactivée pour protéger ta vie privée.';
  static const onlineSourcesTitle = 'Sources en ligne';
  static const appearanceTitle = 'Apparence';
  static const appearanceSystem = 'Système';
  static const appearanceLight = 'Clair';
  static const appearanceDark = 'Sombre';
  static const onlineSourcesDisabled = 'Désactivé';
  static const onlineSourcesEnabled = 'Activé';
  static const onlineLookupEnabled = 'Activer la recherche en ligne';
  static const onlinePrivacyExplanation =
      'Quand cette option est activée, seuls l’ISBN ou le texte recherché sont '
      'envoyés au site interrogé, avec ton adresse IP. Le contenu de ta '
      'bibliothèque n’est jamais envoyé. Aucun compte ni identifiant n’est '
      'utilisé. Rien n’est envoyé lorsque cette option est désactivée et '
      'l’application reste entièrement utilisable hors ligne.';
  static const openLibrary = 'Open Library';
  static const openLibraryDescription = 'Recherche des informations de livres.';
  static const bnf = 'BnF';
  static const bnfDescription = 'Recherche dans le catalogue de la BnF.';
  static const searchOnline = 'Rechercher en ligne';
  static const onlineQueryLabel = 'Titre, auteur ou ISBN';
  static const onlineSearchButton = 'Rechercher';
  static const onlineQueryRequired =
      'Saisissez un titre, un auteur ou un ISBN.';
  static const onlineInvalidIsbn =
      'Cet ISBN est invalide. Vérifiez les chiffres saisis.';
  static const onlineConsentTitle = 'Autoriser la recherche en ligne ?';
  static const onlineConsentExplanation =
      'Le texte ou l’ISBN saisi sera envoyé à la BnF et à Open Library. '
      'Votre adresse IP sera visible par ces services. Aucun compte n’est '
      'utilisé. Rien n’est enregistré dans votre bibliothèque sans validation '
      'du formulaire d’ajout.';
  static const onlineAllow = 'Autoriser';
  static const onlineRefuse = 'Refuser';
  static const onlineConfigureSources = 'Régler les sources en ligne';
  static const onlineNoSourceEnabled =
      'Aucune source de recherche n’est activée.';
  static String onlinePartialFailures(List<String> sources) =>
      'Résultats partiels : '
      '${sources.map((source) => '$source indisponible').join(', ')}.';
  static const onlineNoResults = 'Aucun livre trouvé en ligne.';
  static const onlineErrorNetwork =
      'Connexion au service impossible. Vérifiez votre accès à Internet.';
  static const onlineErrorTimeout =
      'Le service n’a pas répondu à temps. Réessayez plus tard.';
  static const onlineErrorDisabled =
      'La recherche en ligne ou cette source est désactivée.';
  static const onlineErrorOther =
      'Une erreur empêche la recherche auprès de cette source.';
  static const onlineIsbn13 = 'ISBN-13';
  static const onlineSubjects = 'Sujets';
  static const onlineOtherIsbns = 'Autres ISBN';
  static const onlineSourceRecordId = 'Identifiant de la notice';
  static const onlineBnfAttribution = 'Source : BnF (Licence Ouverte)';
  static const onlineOpenLibraryAttribution = 'Source : Open Library';
  static const onlineUseMetadata = 'Utiliser ces informations';
  static const backupNewerVersion =
      'Ce fichier a été créé par une version plus récente de l’application.';
  static const backupInvalidFile =
      'Le fichier de sauvegarde est invalide. Vérifie les problèmes suivants :';
  static const backupInvalidJson = 'Le fichier JSON est invalide.';
  static const backupUnknownFormat = 'Le format de sauvegarde est inconnu.';
  static const backupTooLarge =
      'Le fichier de sauvegarde dépasse la taille maximale de 50 Mo.';
  static const backupExportGenerationFailed =
      'Impossible de générer le fichier de sauvegarde.';
  static const backupFileSaveFailed =
      'Impossible d’enregistrer le fichier de sauvegarde.';
  static const backupValidationFailed =
      'La validation du fichier de sauvegarde a échoué.';
  static const backupSafetyBackupReadFailed =
      'Impossible de lire la sauvegarde de sécurité.';
  static const backupReplacementFailed =
      'Le remplacement de la bibliothèque a échoué. '
      'La bibliothèque n’a pas été modifiée.';
  static const backupReplacementPreparationFailed =
      'Impossible de préparer le remplacement de la bibliothèque.';
  static const backupRestoreFailed =
      'La restauration a échoué. La bibliothèque n’a pas été modifiée.';
  static const backupExportFailed = 'Impossible d’exporter la bibliothèque.';
  static const backupFileReadFailed =
      'Impossible de lire le fichier de sauvegarde choisi.';
  static const backupSafetySaveFailed =
      'La sauvegarde de sécurité a échoué. La bibliothèque n’a pas été modifiée.';
  static const backupSafetyList = 'Sauvegardes de sécurité';
  static const backupNoSafetyBackups = 'Aucune sauvegarde de sécurité.';
  static const backupSafetyRestore = 'Restaurer';
  static const backupSettingsDescription =
      'Exporter, vérifier et restaurer une sauvegarde JSON.';
  static const backupOperationInProgress = 'Opération de sauvegarde en cours';
  static const backupDateLabel = 'Sauvegarde du';
  static const backupInspectFailed =
      'Impossible de vérifier le fichier de sauvegarde.';
  static const backupSafetyListFailed =
      'Impossible de charger les sauvegardes de sécurité.';
  static const backupTechnicalDetails = 'Détails techniques';
  static const backupCopyDetails = 'Copier';
  static const backupDetailsCopied = 'Détails techniques copiés.';
  static const backupCopyDetailsFailed =
      'Impossible de copier les détails techniques.';
  static const addBook = 'Ajouter un livre';
  static const searchBooks = 'Rechercher un livre';
  static const emptyLibrary = 'Votre bibliothèque est encore vide.';
  static const noSearchResults = 'Aucun livre trouvé.';
  static const noLibraryResults = 'Aucun résultat';
  static const filterLibrary = 'Filtrer';
  static const sortLibrary = 'Trier';
  static const apply = 'Appliquer';
  static const reset = 'Réinitialiser';
  static const resetFilters = 'Réinitialiser les filtres';
  static const minimumRating = 'Note minimale';
  static const allRatings = 'Toutes les notes';
  static const allStatuses = 'Tous les statuts';
  static const noGenresAvailable = 'Aucun genre disponible.';
  static const libraryStatusUnread = 'Non lu';
  static const libraryStatusInProgress = 'En cours';
  static const libraryStatusRead = 'Lu';
  static const libraryStatusAbandoned = 'Abandonné';
  static const sortTitleAscending = 'Titre A-Z';
  static const sortTitleDescending = 'Titre Z-A';
  static const sortRecentlyAdded = 'Ajouté récemment';
  static const sortHighestRated = 'Mieux notés';
  static const sortRecentlyRead = 'Lu récemment';
  static const addToFavorites = 'Ajouter aux favoris';
  static const removeFromFavorites = 'Retirer des favoris';
  static const favoritesOnly = 'Favoris uniquement';
  static const favorite = 'Favori';
  static const favoriteOperationFailed = 'Impossible de modifier les favoris.';
  static String libraryBookCount(int count) =>
      '$count ${count == 1 ? 'livre' : 'livres'}';
  static const filtersNotPersisted =
      'Les filtres et le tri ne sont pas conservés après le redémarrage.';
  static const title = 'Titre';
  static const titleRequired = 'Le titre est obligatoire.';
  static const authors = 'Auteurs';
  static const addAuthor = 'Ajouter un auteur';
  static const genres = 'Genres';
  static const addGenre = 'Ajouter un genre';
  static const isbn = 'ISBN';
  static const invalidIsbn =
      'Cet ISBN est invalide. Vérifiez les chiffres saisis.';
  static const scannerTitle = 'Scanner un ISBN';
  static const scannerClose = 'Fermer le scanner';
  static const scannerInstruction =
      'Placez le code-barres du dos du livre dans le cadre';
  static const scannerPrivacy =
      'La lecture se fait sur votre téléphone, rien n\'est enregistré.';
  static const scannerManual = 'Saisir manuellement';
  static const scannerInvalidCode = 'Ce code n\'est pas un ISBN';
  static const scannerCameraDenied = 'La caméra est refusée ou indisponible.';
  static const scannerCameraUnavailable =
      'Aucune caméra n’est disponible sur cet appareil.';
  static const scannerCameraSettings =
      'Dans les réglages Android de Bookshelf, ouvrez Autorisations > Caméra '
      'et choisissez Autoriser.';
  static const scannerRetryPermission = 'Redemander l’autorisation';
  static const scannerOpenSettings = 'Ouvrir les réglages';
  static const scannerTorchOn = 'Allumer la lampe';
  static const scannerTorchOff = 'Éteindre la lampe';
  static const scannerUnexpectedError = 'Impossible d\'ouvrir le scanner.';
  static const scannerTechnicalDetails = 'Détails techniques';
  static const scannerUnknownError = 'Erreur inconnue';
  static const scannerMissingErrorCause =
      'Le scanner a signalé une erreur sans en préciser la cause.';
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
  static const clearPurchaseDate = 'Effacer la date d’achat';
  static const price = 'Prix';
  static const purchasePlace = 'Lieu d’achat';
  static const copyCondition = 'État';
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
  static const bookDetail = 'Fiche du livre';
  static const editBook = 'Modifier le livre';
  static const saveChanges = 'Enregistrer les modifications';
  static const addEditionTitle = 'Ajouter une édition';
  static const editEditionTitle = 'Modifier une édition';
  static const editCopyTitle = 'Modifier un exemplaire';
  static const addCopy = 'Ajouter un exemplaire';
  static const addEdition = 'Ajouter une autre édition';
  static const addCopyWithEdition = 'Ajouter aussi un exemplaire';
  static const addCopyToThisBook = 'Ajouter un exemplaire à ce livre';
  static const edition = 'Édition';
  static const copies = 'Exemplaires';
  static const deleteBook = 'Supprimer le livre';
  static const confirmDeleteBook = 'Voulez-vous vraiment supprimer ce livre ?';
  static const bookDeleted = 'Livre supprimé';
  static const deleteEdition = 'Supprimer l’édition';
  static String confirmDeleteEdition(int copyCount) =>
      'Cette édition et ses $copyCount '
      '${copyCount == 1 ? 'exemplaire' : 'exemplaires'} seront supprimés.';
  static String editionDeleted(int copyCount) =>
      'Édition supprimée avec $copyCount '
      '${copyCount == 1 ? 'exemplaire' : 'exemplaires'}.';
  static const editionRestored = 'Édition restaurée.';
  static const deleteCopy = 'Supprimer l’exemplaire';
  static const confirmDeleteCopy =
      'Voulez-vous vraiment supprimer cet exemplaire ?';
  static const copyDeleted = 'Exemplaire supprimé.';
  static const copyRestored = 'Exemplaire restauré.';
  static const lastEditionCannotBeDeleted =
      'C’est la dernière édition active. Supprimez le livre à la place.';
  static const copyHasActiveLoan =
      'Cet exemplaire a un prêt ou un emprunt en cours. Rendez-le avant de le supprimer.';
  static const editionHasActiveLoan =
      'Un exemplaire de cette édition a un prêt ou un emprunt en cours. Rendez-le avant de supprimer l’édition.';
  static const editionIsbnConflict =
      'Cet ISBN est déjà utilisé par une autre édition active.';
  static const copyParentEditionDeleted =
      'Restaurez d’abord l’édition avant de restaurer cet exemplaire.';
  static const editionParentWorkDeleted =
      'Restaurez d’abord le livre avant de restaurer cette édition.';
  static const workItemNotFound =
      'Cette édition ou cet exemplaire est introuvable.';
  static const editionCopyOperationFailed =
      'Impossible d’effectuer cette opération.';
  static const edit = 'Modifier';
  static const noBookFound = 'Ce livre est introuvable.';
  static const detailLoadingFailed = 'Impossible de charger la fiche.';
  static const addFailed = 'Impossible d’ajouter l’élément.';
  static const deleteFailed = 'Impossible de supprimer le livre.';
  static const restoreFailed = 'Impossible de restaurer le livre.';
  static const isbnLabel = 'ISBN';
  static const pageCountLabel = 'Pages';
  static const purchasedOn = 'Acheté le';

  static const copyOrigin = 'Origine de l’exemplaire';
  static const ownedOrigin = 'Je le possède';
  static const borrowedOrigin = 'Je l’emprunte';
  static String copyNumber(int number) => 'Exemplaire $number';
  static const copyOwned = 'À moi';
  static const lendCopy = 'Prêter';
  static const lentToLabel = 'Prêté à';
  static const borrowedFromLabel = 'Emprunté à';
  static const loanPersonTo = 'Prêté à';
  static const loanPersonFrom = 'Emprunté à';
  static const loanSince = 'depuis';
  static const loanStartDate = 'Date du prêt';
  static const borrowedStartDate = 'Date d’emprunt';
  static const loanDueDate = 'À rendre le';
  static const loanReturnDate = 'Date de retour';
  static const chooseLoanDueDate = 'Choisir une date de retour prévue';
  static const noLoanDueDate = 'Aucune date de retour prévue';
  static const clearLoanDueDate = 'Effacer la date de retour prévue';
  static const overdueLoan = 'En retard';
  static const markLoanReturned = 'Marquer comme rendu';
  static const returnBorrowedCopy = 'Rendre le livre';
  static const editLoanDueDate = 'Modifier le retour prévu';
  static const loanHistory = 'Historique des prêts';
  static const loanOngoing = 'En cours';
  static const loanReturned = 'Rendu';
  static const deleteLoan = 'Supprimer le prêt';
  static const confirmDeleteLoanTitle = 'Supprimer ce prêt ?';
  static const confirmDeleteLoan =
      'Ce prêt sera retiré de l’historique. Cette action est définitive.';
  static const loanPersonRequired = 'Le nom de la personne est obligatoire.';
  static const loanStartDateInFuture =
      'La date du prêt ne peut pas être dans le futur.';
  static const loanDueDateBeforeStart =
      'La date de retour prévue ne peut pas précéder le début du prêt.';
  static const loanReturnDateBeforeStart =
      'La date de retour ne peut pas précéder le début du prêt.';
  static const loanReturnDateInFuture =
      'La date de retour ne peut pas être dans le futur.';
  static const loanCopyNotFound = 'Cet exemplaire est introuvable.';
  static const loanCopyNotOwned = 'Cet exemplaire ne vous appartient pas.';
  static const loanCopyNotBorrowed =
      'Cet exemplaire n’est pas enregistré comme emprunté.';
  static const loanAlreadyInProgress =
      'Un prêt est déjà en cours pour cet exemplaire.';
  static const loanNotFound = 'Ce prêt est introuvable.';
  static const loanAlreadyReturned = 'Ce prêt a déjà été rendu.';
  static const borrowedCopyRequiresLoan =
      'Un exemplaire emprunté doit avoir un emprunt associé.';
  static const ownedCopyCannotHaveLoan =
      'Un exemplaire possédé ne peut pas recevoir un emprunt.';
  static const borrowedLoanCannotBeDeleted =
      'Un emprunt ne peut pas être supprimé.';
  static const invalidCopyOrigin = 'L’origine de cet exemplaire est invalide.';
  static const loanOperationFailed = 'Impossible de modifier ce prêt.';
  static const loanSuggestionsUnavailable =
      'Les suggestions de noms sont indisponibles.';
  static const possession = 'Possession';
  static const filterPossessed = 'Possédés';
  static const filterLent = 'Prêtés';
  static const filterBorrowed = 'Empruntés';
  static const filterOverdue = 'En retard';
  static const filterReturned = 'Rendus';
  static const loanStatusReturnedOn = 'Rendu le';
  static String loanStartLabel(DateTime date) =>
      'depuis le ${formatDate(date)}';
  static String loanDueLabel(DateTime date) =>
      'à rendre le ${formatDate(date)}';
  static String lentTo(String name) => '$loanPersonTo $name';
  static String borrowedFrom(String name) => '$loanPersonFrom $name';
  static String lentBadge(String name, DateTime? dueOn) =>
      dueOn == null ? lentTo(name) : '${lentTo(name)} · ${formatDate(dueOn)}';
  static String borrowedBadge(String name, DateTime? dueOn) => dueOn == null
      ? borrowedFrom(name)
      : '${borrowedFrom(name)} · ${formatDate(dueOn)}';
  static String loanStatusLabel(String direction, String name) =>
      '$direction $name';
  static String loanHistoryTitle(String direction, String name) =>
      '$direction $name';

  static const reading = 'Lecture';
  static const startReading = 'Commencer la lecture';
  static const markAsRead = 'Marquer comme lu';
  static const reread = 'Relire';
  static const startReadingDialogTitle = 'Commencer une lecture';
  static const startDate = 'Date de début';
  static const finishDate = 'Date de fin';
  static const readingDatePickerHelp = 'Choisir une date de lecture';
  static const updatePage = 'Mettre à jour la page';
  static const currentPage = 'Page actuelle';
  static const finishReading = 'Terminer';
  static const finishReadingDialogTitle = 'Terminer la lecture';
  static const abandonReading = 'Abandonner';
  static const confirmAbandonTitle = 'Abandonner la lecture ?';
  static const confirmAbandon =
      'Voulez-vous vraiment abandonner cette lecture ?';
  static const confirmDeleteReadingTitle = 'Supprimer la lecture ?';
  static const confirmDeleteReading =
      'Cette lecture sera retirée de l’historique. Cette action est définitive.';
  static const deleteReading = 'Supprimer la lecture';
  static const readingHistory = 'Historique des lectures';
  static const readingInProgress = 'En cours';
  static const readingFinished = 'Terminée';
  static const readingAbandoned = 'Abandonnée';
  static const readingStartedOn = 'Début';
  static const readingFinishedOn = 'Fin';
  static const unknownDate = 'Date inconnue';
  static const finishDatePrecision = 'Précision de la date de fin';
  static const unknownPrecision = 'Inconnue';
  static const yearPrecision = 'Année';
  static const monthPrecision = 'Mois';
  static const dayPrecision = 'Jour';
  static const year = 'Année';
  static const month = 'Mois';
  static const lastPage = 'Dernière page';
  static const noPageRecorded = 'Aucune page enregistrée';
  static const pageNumberRequired = 'Saisissez un numéro de page valide.';
  static String pageNumberTooHigh(int pageCount) =>
      'La page ne peut pas dépasser $pageCount.';
  static String pageProgress(int currentPage, int pageCount, int percent) =>
      'Page $currentPage sur $pageCount ($percent %)';
  static String pageOnly(int currentPage) => 'Page $currentPage';
  static const optionalRating = 'Note facultative';
  static const editRating = 'Modifier la note';
  static const removeRating = 'Retirer la note';
  static const saveRating = 'Enregistrer la note';
  static const noRating = 'Aucune note';
  static String ratingLabel(int halfStars) =>
      'Note : ${ratingAccessibility(halfStars)}';
  static const readingOperationFailed =
      'Impossible de mettre à jour le suivi de lecture.';
  static const readingDateInFuture = 'La date ne peut pas être dans le futur.';
  static const readingDateBeforeStart =
      'La date de fin ne peut pas précéder la date de début.';
  static const readingAlreadyInProgress =
      'Une lecture est déjà en cours pour ce livre.';
  static const invalidReadingPage = 'Le numéro de page est invalide.';
  static const readingNotFound = 'Cette lecture est introuvable.';
  static const readingLoadingFailed = 'Impossible de charger les lectures.';

  static const statisticsEmptyLibrary = 'Votre bibliothèque est encore vide.';
  static const statisticsLoadingFailed =
      'Impossible de charger les statistiques.';
  static const statisticsLibrary = 'Bibliothèque';
  static const statisticsStatusDistribution = 'Répartition par statut';
  static const statisticsStatusToRead = 'À lire';
  static const statisticsFinishedReadingsByYear =
      'Lectures terminées par année';
  static const statisticsUnknownYear = 'Année inconnue';
  static const statisticsNoFinishedReadings = 'Aucune lecture terminée.';
  static const statisticsAverageRating = 'Note moyenne';
  static const statisticsRatedWork = 'œuvre notée';
  static const statisticsRatedWorks = 'œuvres notées';
  static const statisticsPagesRead = 'Pages lues';
  static const statisticsPage = 'page';
  static const statisticsPages = 'pages';
  static const statisticsMostPresentGenres = 'Genres les plus présents';
  static const statisticsNoGenres = 'Aucun genre disponible.';
  static const statisticsLentLoans = 'Prêtés en cours';
  static const statisticsBorrowedLoans = 'Empruntés en cours';
  static const statisticsOverdueLoans = 'En retard';
  static const statisticsLoan = 'prêt';
  static const statisticsLoans = 'prêts';
  static const statisticsFinishedReading = 'lecture terminée';
  static const statisticsFinishedReadings = 'lectures terminées';
  static const statisticsReadingWithoutPageCount =
      'lecture sans nombre de pages';
  static const statisticsReadingsWithoutPageCount =
      'lectures sans nombre de pages';
  static String statisticsCount(int count, String singular, String plural) =>
      '$count ${count == 1 ? singular : plural}';
  static String statisticsRatingValue(double rating, int workCount) =>
      '${rating.toStringAsFixed(1).replaceFirst('.', ',')} sur 5 · '
      '${statisticsCount(workCount, statisticsRatedWork, statisticsRatedWorks)}';
  static String statisticsPagesValue(int pageCount, int missingReadings) =>
      missingReadings == 0
      ? statisticsCount(pageCount, statisticsPage, statisticsPages)
      : 'Au moins ${statisticsCount(pageCount, statisticsPage, statisticsPages)} ; '
            '${statisticsCount(missingReadings, statisticsReadingWithoutPageCount, statisticsReadingsWithoutPageCount)}.';
  static String statisticsLoanValue(int count) =>
      statisticsCount(count, statisticsLoan, statisticsLoans);
  static String statisticsFinishedReadingsValue(int count) => statisticsCount(
    count,
    statisticsFinishedReading,
    statisticsFinishedReadings,
  );
  static const statisticsLoanSection = 'Prêts et emprunts';

  static const collections = 'Collections';
  static const createCollection = 'Créer une collection';
  static const renameCollection = 'Renommer la collection';
  static const deleteCollection = 'Supprimer la collection';
  static const confirmDeleteCollection =
      'Voulez-vous vraiment supprimer cette collection ?';
  static const collectionDeleted = 'Collection supprimée';
  static const collectionName = 'Nom de la collection';
  static const collectionNameRequired =
      'Le nom de la collection est obligatoire.';
  static const collectionNameTooLong =
      'Le nom de la collection ne peut pas dépasser 60 caractères.';
  static const collectionNameAlreadyUsed = 'Une collection porte déjà ce nom.';
  static const collectionNotFound = 'Cette collection est introuvable.';
  static const collectionWorkNotFound = 'Ce livre est introuvable.';
  static const collectionsLoadingFailed =
      'Impossible de charger les collections.';
  static const collectionOperationFailed =
      'Impossible de modifier la collection.';
  static const noCollections = 'Aucune collection pour le moment.';
  static const noCollectionsAvailable = 'Aucune collection disponible.';
  static const emptyCollection = 'Cette collection ne contient aucun livre.';
  static const addToCollection = 'Ajouter à une collection';
  static const createNewCollection = 'Nouvelle collection';
  static const saveCollection = 'Enregistrer la collection';
  static const noCollectionWorks = 'Aucun livre dans cette collection.';
}
