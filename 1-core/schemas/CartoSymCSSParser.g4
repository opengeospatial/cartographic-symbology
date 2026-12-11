parser grammar CartoSymCSSParser;
options { tokenVocab=CartoSymCSSLexer; }

///////////////////////////////
// High level style sheet rules
///////////////////////////////

// Each style sheet, included or not, has its metadata lines (with its
// .include directives) first, then its variables and variable controls,
// then its styling rules. Included style sheets are merged section by
// section (/req/cscss/include), so the result keeps that order.
styleSheet: metadata* (variableDef | variableControl)* stylingRuleList?;

// A unit name (px, m, mm...) is a unit only after a number (see expConstant);
// anywhere else it is an identifier, as any other name.
identifier: IDENTIFIER | UNIT;

variable: AT_SIGN identifier;

variableDef: variable EQ expression SEMI;

// The control an application can offer to override a variable
// (/req/cscss/variable-controls); it does not set the variable's value.
variableControl: variable LCBR propertyAssignmentList? SEMI? RCBR SEMI;

metadata:
    '.' IDENTIFIER CHARACTER_LITERAL;

// NOTE: Only .name is valid for stylingRuleName
stylingRuleName:
    '.' IDENTIFIER CHARACTER_LITERAL;

stylingRuleList:
     stylingRule
   | stylingRuleList stylingRule;

stylingRule:
   ( selector )*
   LCBR
      stylingRuleName?
      (propertyAssignmentList SEMI)?
      stylingRuleList?
   RCBR;

selector:
     identifier
   | LSBR expression RSBR ;

///////////////////////////////
// Expressions

idOrConstant:
     identifier
   | expConstant;

tupleElement:
     idOrConstant
   | variable;

tuple:
     tupleElement tupleElement
   | tuple tupleElement;

expression:
     idOrConstant
   | variable   // Above tuple, so that `@x - 4` is a subtraction, as `x - 4` is

   | expression DOT identifier   // Member access

   | expString
   | expCall
   | expArray

   | expInstance

   | LPAR expression RPAR

   | expression LSBR expression RSBR  // Indexing

   // Above the unary operator, so that in `-4 2` the sign belongs to the first element
   | tuple

   // Operations
   | expression arithmeticOperatorExp expression
   // Below ^, so that `-a ^ 2` is `-(a ^ 2)`, as in mathematics
   | unaryArithmeticOperator expression
   | expression arithmeticOperatorMul expression
   | expression arithmeticOperatorAdd expression
   | expression relationalOperator expression
   | expression betweenOperator betweenBound AND betweenBound
   | unaryLogicalOperator expression
   | expression AND expression
   | expression OR expression
   | <assoc=right> expression QUESTION expression COLON expression
   ;

// Operands of "between": numeric primary expressions and arithmetic on them
// (no and / or / comparison), so that the "and" separating the bounds is never
// part of a bound. A parenthesized expression can still hold anything.
betweenBound:
     idOrConstant
   | expCall
   | variable
   | LPAR expression RPAR
   | betweenBound DOT identifier
   | betweenBound LSBR expression RSBR
   | betweenBound arithmeticOperatorExp betweenBound
   | unaryArithmeticOperator betweenBound   // Below ^, as in expression
   | betweenBound arithmeticOperatorMul betweenBound
   | betweenBound arithmeticOperatorAdd betweenBound
   ;

// A sign directly before a number is part of the constant: `-1` is the number -1, not an operation on 1.
expConstant: (PLUS | MINUS)? NUMERIC_LITERAL UNIT? | NEGATIVE_NUMERIC_LITERAL UNIT? | HEX_LITERAL;

expString: CHARACTER_LITERAL;

///////////////////////////////
// Expressions: Instances

expInstance:
   identifier?
   LCBR
      propertyAssignmentInferredList?
      SEMI?
   RCBR |
   identifier
   LPAR
      propertyAssignmentInferredList?
      SEMI?
   RPAR
   ;

lhValue:
     identifier
   | lhValue DOT identifier
   | lhValue LSBR expConstant RSBR ;

propertyAssignment:
   lhValue COLON expression;

propertyAssignmentList:
     propertyAssignment
   | propertyAssignmentList SEMI propertyAssignment;

propertyAssignmentInferred:
     propertyAssignment
   | expression
   ;

propertyAssignmentInferredList:
     propertyAssignmentInferred
   | propertyAssignmentInferredList SEMI propertyAssignmentInferred
   | propertyAssignmentInferredList COMMA propertyAssignmentInferred
   ;

///////////////////////////////
// Expressions: Arrays

expArray:
     LSBR arrayElements? RSBR
   | LPAR arrayElements? RPAR;

arrayElements:
     expression
   | arrayElements COMMA expression ;

///////////////////////////////
// Expressions: Function calls

expCall: identifier LPAR arguments? RPAR ;

arguments:
   expression
   | arguments COMMA expression;

unaryLogicalOperator: NOT ;

unaryArithmeticOperator: MINUS;

arithmeticOperatorExp:
   POW;

arithmeticOperatorMul:
     MUL
   | DIV
   | IDIV
   | MOD;

arithmeticOperatorAdd:
     MINUS
   | PLUS
;

relationalOperator:
     EQ
   | NEQ
   | LT
   | LTEQ
   | GT
   | GTEQ
   | IN
   | NOT IN
   | IS NOT
   | IS
   | LIKE
   | NOT LIKE;

betweenOperator:
     BETWEEN
   | NOT BETWEEN;
