# SCADEditor — Engineering constraints

- **The OpenSCAD parser is written in-house, in Swift.** No tree-sitter or other
  parser library. **Why:** the app is a public demonstration of engineering
  ability, and the parser is its centrepiece; adopting one would demonstrate
  only integration.
- **One parser drives every language feature.** Coloring, folding, pairing,
  completion, refactoring, and scope warnings all read the same parse tree and
  scope resolution; none keeps its own lexer or regular expressions. **Why:** two
  readings of the language drift apart, and a refactoring tool that disagrees
  with the colorer is wrong in one of them.
- **Scope resolution follows OpenSCAD's semantics exactly:** lexical scopes, the
  last assignment in a scope wins for the whole scope, and `$` variables are
  scoped by call, not by where they are written. **Why:** rename, extract,
  inline, and scope warnings are only correct if they resolve names the way
  OpenSCAD does.
- **The editor is native**, built on the AppKit text system, never a web editor
  in a `WKWebView`. Folding, pairing, and completion are built here. **Why:**
  precise control, and the work stays demonstrable Swift.
