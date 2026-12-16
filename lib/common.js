// Returns the ILTJ source name, otherwise the MS name is returned with its final extension removed.
function outputName(msName) {
  var id = msName.match(/ILTJ\d{6}\.\d{2}[+\-]\d{6}\.\d{1}/);
  return id ? id[0] : msName.replace(/\.[A-Za-z][^.]*$/, "");
}

// Returns the selfcal cycle number in a file's basename, or -1 if there is none.
function cycleNum(f) {
  var m = f.basename.match(/selfcalcycle(\d+)/);
  return m ? parseInt(m[1], 10) : -1;
}
