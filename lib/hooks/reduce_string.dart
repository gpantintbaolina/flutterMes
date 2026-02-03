String reduceString(String texto, {int longitudMaxima = 8}) {
  if (texto.length <= longitudMaxima) {
    return texto;
  } else {
    String textoReducido = texto.substring(0, longitudMaxima);
    return "$textoReducido...";
  }
}
