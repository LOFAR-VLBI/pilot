// Returns the ILTJ source name, otherwise the MS name is returned with its final extension removed.
function outputName(msName) {
  var id = msName.match(/ILTJ\d{6}\.\d{2}[+\-]\d{6}\.\d{1}/);
  return id ? id[0] : msName.replace(/\.[A-Za-z][^.]*$/, "");
}
