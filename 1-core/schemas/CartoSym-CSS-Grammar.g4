parser grammar CartoSymCSSGrammar;
options { tokenVocab=CartoSymCSSLexer; }

///////////////////////////////
// High level style sheet rules
///////////////////////////////

styleSheet: metadata* variableDef* stylingRuleList?;

variable: AT_SIGN IDENTIFIER;

variableDef: variable EQ expression SEMI;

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
     IDENTIFIER
   | LSBR expression RSBR ;

///////////////////////////////
// Expressions

idOrConstant:
     IDENTIFIER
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

   | expression DOT IDENTIFIER   // Member access

   | expString
   | expCall
   | expArray

   | expInstance

   | LPAR expression RPAR

   | expression LSBR expConstant RSBR  // Indexing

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

// Operands of "between": arithmetic expressions only (no and / or / comparison),
// so that the "and" separating the bounds is never part of a bound.
betweenBound:
     idOrConstant
   | expString
   | expCall
   | expArray
   | expInstance
   | variable
   | LPAR expression RPAR
   | betweenBound DOT IDENTIFIER
   | betweenBound LSBR expConstant RSBR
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
   IDENTIFIER?
   LCBR
      propertyAssignmentInferredList?
      SEMI?
   RCBR |
   IDENTIFIER
   LPAR
      propertyAssignmentInferredList?
      SEMI?
   RPAR
   ;

lhValue:
     IDENTIFIER
   | lhValue DOT IDENTIFIER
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

expCall: IDENTIFIER LPAR arguments? RPAR ;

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
   | IS
   | IS NOT
   | LIKE
   | NOT LIKE;

betweenOperator:
     BETWEEN
   | NOT BETWEEN;
