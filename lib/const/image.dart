String getImage(String type) {
  switch (type) {
    case 'default':
      return 'lib/assets/default.png';
    case 'analyzing':
      return 'lib/assets/analyzing.png';
    case 'talking':
      return 'lib/assets/talking.png';
    case 'death':
      return 'lib/assets/death_image.png';
    case 'sad':
      return 'lib/assets/sad_image.png';
    case 'vitality':
      return 'lib/assets/vitality_image.png';
    case 'fighting':
      return 'lib/assets/fighting_image.png';
    case 'heartbroken':
      return 'lib/assets/heartbroken_image.png';
    default:
      return 'lib/assets/default.png';
  }
}
