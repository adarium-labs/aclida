# spark_mode.awk
#
# Unit-level SPARK_Mode reader for one Ada source (a file argument, or a blob on standard input
# when run with "-"). Shared by tools/pre_review.sh (MASKING: added units) and
# tools/check_spark_mode_ratchet.sh (the repository-wide ratchet). Run as: awk -f tools/spark_mode.awk FILE
#
# Prints one tab-separated line:
#   EXPLICIT <kind> <line> <on|off>   the unit states its mode: on its declaration header (aspect), on a
#                                     pragma that starts its section after 'is', or by a configuration
#                                     pragma before it (header first, then section, then configuration);
#   MISSING  <kind> <line> -          it does not (the project convention FAIL);
#   UNDET    - <line> <reason>        a form this reader does not parse: never guessed as explicit.
# Comments and literals are blanked first. Only the context clauses, the configuration pragmas, the header
# of the first library unit and the pragmas that start its section are read: nested declarations, the
# private part and the rest of the file never count.
BEGIN {
   split("when return then else elsif if in of and or not xor mod rem abs case while until is new others", kl, " ")
   for (q in kl) kw[kl[q]] = 1
}
function push(t, ln) { nt++; TK[nt] = t; TL[nt] = ln }
function tick_before(   p) {
   if (nt == 0) return 0
   p = TK[nt]
   if (p == ")") return 1
   return (p ~ /^[a-z][a-z0-9_]*$/ && !(p in kw))
}
function emit_undet(ln, why) { printf "UNDET\t-\t%d\t%s\n", ln, why }
# stmt_end(k): the index after the ";" that ends the statement starting at k (outside parentheses).
function stmt_end(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")") d--
      else if (TK[k] == ";" && d <= 0) return k + 1
      k++
   }
   return nt + 1
}
# after_paren(k): the index after the parenthesis group that opens at k.
function after_paren(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")" && --d == 0) return k + 1
      k++
   }
   return nt + 1
}
# spark_val(p, pr): the value of a SPARK_Mode whose name ends just before token p: "on", "off" or "?".
# pr = 1 for a pragma, which has exactly three legal forms: "pragma SPARK_Mode;", "(On);" and "(Off);" (the
# "=>" association is the aspect form and is not a pragma); pr = 0 for an aspect ("with SPARK_Mode => On").
function spark_val(p, pr) {
   if (pr) {
      if (TK[p] == ";") return "on"
      if (TK[p] == "(" && TK[p + 2] == ")" && TK[p + 3] == ";" && (TK[p + 1] == "on" || TK[p + 1] == "off"))
         return TK[p + 1]
      return "?"
   }
   if (TK[p] == "=>") return (TK[p + 1] == "on" || TK[p + 1] == "off") ? TK[p + 1] : "?"
   if (TK[p] == "(") return (TK[p + 2] == ")" && (TK[p + 1] == "on" || TK[p + 1] == "off")) ? TK[p + 1] : "?"
   if (TK[p] == ";" || TK[p] == "," || TK[p] == "is") return "on"
   return "?"
}
# scan_formals(k): the index of the declaration keyword (or of its private) after the generic formals.
# A formal subprogram or formal package is introduced by "with": it is not the unit.
function scan_formals(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")") d--
      else if (d == 0 && TK[k] ~ /^(package|procedure|function)$/ && TK[k - 1] != "with") return k
      else if (d == 0 && TK[k] == "private" && TK[k + 1] ~ /^(package|procedure|function)$/) return k
      k++
   }
   return nt + 1
}
{
   s = $0
   sub(/\r$/, "", s)
   n = length(s)
   i = 1
   while (i <= n) {
      c = substr(s, i, 1)
      if (c == " " || c == "\t") { i++; continue }
      if (c == "-" && substr(s, i + 1, 1) == "-") break
      if (c == "\"") {
         j = i + 1
         while (j <= n) {
            d = substr(s, j, 1)
            if (d == "\"") { if (substr(s, j + 1, 1) == "\"") { j += 2; continue } break }
            j++
         }
         push("<str>", NR)
         i = j + 1
         continue
      }
      if (c == "\047") {
         if (substr(s, i + 2, 1) == "\047" && !tick_before()) { push("<chr>", NR); i += 3; continue }
         push("\047", NR)
         i++
         continue
      }
      if (c ~ /[A-Za-z]/) {
         j = i
         while (j <= n && substr(s, j, 1) ~ /[A-Za-z0-9_]/) j++
         push(tolower(substr(s, i, j - i)), NR)
         i = j
         continue
      }
      if (c ~ /[0-9]/) {
         j = i
         while (j <= n && substr(s, j, 1) ~ /[A-Za-z0-9_#.]/) j++
         push("<num>", NR)
         i = j
         continue
      }
      if (c == "=" && substr(s, i + 1, 1) == ">") { push("=>", NR); i += 2; continue }
      push(c, NR)
      i++
   }
}
END {
   k = 1
   cfg = ""
   while (k <= nt) {
      if ((TK[k] == "limited" || TK[k] == "private") && TK[k + 1] == "with") { k = stmt_end(k); continue }
      if (TK[k] == "with" || TK[k] == "use") { k = stmt_end(k); continue }
      if (TK[k] == "pragma") {
         if (TK[k + 1] == "spark_mode" && cfg != "?") cfg = spark_val(k + 2, 1)
         k = stmt_end(k)
         continue
      }
      break
   }
   if (k > nt) { emit_undet(1, "no unit declaration"); exit }
   first = k
   u = k
   gen = 0; subu = 0; priv = 0
   if (TK[u] == "generic") {
      gen = 1
      u = scan_formals(u + 1)
   } else if (TK[u] == "separate") {
      if (TK[u + 1] != "(") { emit_undet(TL[first], "separate without a parent name"); exit }
      subu = 1
      u = after_paren(u + 1)
   }
   if (TK[u] == "private") { priv = 1; u++ }
   if (TK[u] != "package" && TK[u] != "procedure" && TK[u] != "function") {
      emit_undet(TL[first], "no unit declaration"); exit
   }
   kwd = TK[u]
   h = u + 1
   base = (kwd == "package") ? "package spec" : "subprogram"
   if (kwd == "package" && TK[u + 1] == "body") { base = "package body"; h = u + 2 }
   d = 0; hend = h; hmode = ""; why = ""
   while (hend <= nt) {
      t = TK[hend]
      if (t == "(") d++
      else if (t == ")") d--
      else if (d == 0 && (t == "is" || t == ";")) break
      else if (d == 0 && t == "renames") { why = "renaming"; break }
      else if (d == 0 && t == "spark_mode" && hmode == "") hmode = spark_val(hend + 1, 0)
      hend++
   }
   if (why == "" && hend > nt) why = "unterminated declaration"
   inst = 0
   if (why == "" && TK[hend] == "is") {
      if (TK[hend + 1] == "new") inst = 1
      else if (TK[hend + 1] == "separate") why = "body stub"
      else if (TK[hend + 1] == "abstract") why = "abstract subprogram"
   }
   if (why != "") { emit_undet(TL[first], why); exit }
   if (inst) {
      # A library-level instantiation takes no SPARK_Mode aspect: only a configuration pragma before the unit
      # states it. An aspect or a pragma elsewhere in the file is ignored.
      kind = kwd " instantiation"
      if (TK[u - 1] == "private") kind = "private " kind
      if (cfg == "") {
         emit_undet(TL[first], "generic instantiation without a configuration pragma SPARK_Mode before the unit, " \
            "write pragma SPARK_Mode (On); ahead of it")
      } else if (cfg == "?") emit_undet(TL[first], "SPARK_Mode value is not on or off")
      else printf "EXPLICIT\t%s\t%d\t%s\n", kind, TL[first], cfg
      exit
   }
   if (kwd != "package") base = (TK[hend] == "is") ? "subprogram body" : "subprogram spec"
   if (subu) base = "subunit"
   kind = base
   if (gen) kind = "generic " kind
   if (priv) kind = "private " kind
   fin = hmode
   if (fin == "" && TK[hend] == "is") {
      sec = ""
      k2 = hend + 1
      while (TK[k2] == "pragma") {
         if (TK[k2 + 1] == "spark_mode" && sec == "") sec = spark_val(k2 + 2, 1)
         k2 = stmt_end(k2)
      }
      fin = sec
   }
   if (fin == "") fin = cfg
   if (fin == "") printf "MISSING\t%s\t%d\t-\n", kind, TL[first]
   else if (fin == "?") emit_undet(TL[first], "SPARK_Mode value is not on or off")
   else printf "EXPLICIT\t%s\t%d\t%s\n", kind, TL[first], fin
}
