# Largest text size for code

**Choice made (issue #275):** code and line numbers in `CodeBlock` stop growing at the `accessibility2` text size, about twice the default. Everything around the code keeps scaling to `accessibility5`.

**Why:** at `accessibility5` only five to eight characters of a line fit on a phone, so reading or comparing lines meant scrolling sideways blind. A cap is the simpler of the two options in the issue.

**What is left:** at the cap roughly 15 characters fit per line, by calculation, so long lines still scroll sideways. That is under the 18 the issue hoped for.

**What would change it:** learners who need larger code, or complaints about sideways scrolling. The other option is to wrap long lines with a hanging indent at accessibility sizes, which must keep line selection and blanks working. Lowering the cap to `accessibility1` would fit about 18 characters.
