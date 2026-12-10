parser grammar CartoSymCSSParser;
options { tokenVocab=CartoSymCSSLexer; }

///////////////////////////////
// High level style sheet rules
///////////////////////////////

styleSheet: metadata* variableDef* stylingRuleList?;

// A unit name (px, m, mm...) is a unit only after a number (see expConstant);
// anywhere else it is an identifier, as any other name. So is a WKT geometry type (see functionName).
identifier: IDENTIFIER | UNIT | WKT_TYPE;

variable: AT_SIGN identifier;

variableDef: variable EQ value SEMI;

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
//
// Where an expression is written decides whether it can be a tuple:
// - value: the value of a property or a variable, a member of an instance (see expInstance), the coordinates of
//   a WKT geometry, and the arrays, parentheses and operations in them. A tuple can be given here.
// - expression: a selector, an argument of a function call, an index, a bound of `between`, the condition of a
//   conditional (`?:`), also inside a value. No tuple can be given here.
// A NEGATIVE_NUMERIC_LITERAL (a `-` that follows whitespace and comes directly before a number) after an operand
// starts a new element of a tuple in a value, and is a subtraction in an expression, as in CQL2-Text:
// `position: 10 -4` is the point (10, -4), while `[a -4 > 0]` is `[a - 4 > 0]` and `max(a -2, 4)` is `max(a - 2, 4)`.

idOrConstant:
     identifier
   | expConstant;

tupleElement:
     idOrConstant
   | variable;

tuple:
     tupleElement tupleElement
   | tuple tupleElement;

// Where no tuple can be given
expression:
     operand

   // Operations
   | expression arithmeticOperatorExp expression
   // Below ^, so that `-a ^ 2` is `-(a ^ 2)`, as in mathematics
   | unaryArithmeticOperator expression
   | expression arithmeticOperatorMul expression
   | expression arithmeticOperatorAdd expression
   | expression subtrahend   // `a -4`, the subtraction `a - 4`
   | expression relationalOperator expression
   | expression betweenOperator betweenBound AND betweenBound
   | unaryLogicalOperator expression
   | expression AND expression
   | expression OR expression
   | <assoc=right> expression QUESTION expression COLON expression
   ;

// An operand of an expression, with member access and indexing
operand:
     idOrConstant
   | variable
   | expString
   | expCall
   // Above expArray, so that an expression in parentheses is grouping, as in CQL2-Text;
   // with a comma or empty, as in `(1, 2)` or `()`, the parentheses make an array
   | LPAR expression RPAR
   | expArray
   | expInstance
   | operand DOT identifier            // Member access
   | operand LSBR expression RSBR      // Indexing
   ;

// A NEGATIVE_NUMERIC_LITERAL after an operand, where no tuple can be given, with what binds more tightly than
// a subtraction: `a -4 * 2` is `a - (4 * 2)`. The number keeps its sign, so the subtraction is the sum of the
// operand and the subtrahend; as for `-2 ^ 2`, clause 16 applies the sign of `-4 ^ 2` to the result.
subtrahend:
     NEGATIVE_NUMERIC_LITERAL UNIT?
   | subtrahend (arithmeticOperatorExp | arithmeticOperatorMul) factor;

// An operand of `^`, `*`, `/`, `div` or `%` in a subtrahend
factor:
     unaryArithmeticOperator factor
   | operand (arithmeticOperatorExp factor)?;

// Where a tuple can be given
value:
     valueOperation
   // The condition is a boolean, so it is an expression, as a selector is: `x -4 > 0 ? 1 : 0` is
   // `x - 4 > 0 ? 1 : 0`. The results are values: `a ? 10 -4 : 0 0` gives a tuple
   | expression QUESTION value COLON value
   ;

// A value without a conditional, other than one in parentheses
valueOperation:
     valueOperand

   // Above the unary operator, so that in `-4 2` the sign belongs to the first element.
   // Below valueOperand, so that `x - 4` and `@x - 4` are subtractions
   | tuple

   // Operations
   | valueOperation arithmeticOperatorExp valueOperation
   // Below ^, so that `-a ^ 2` is `-(a ^ 2)`, as in mathematics
   | unaryArithmeticOperator valueOperation
   | valueOperation arithmeticOperatorMul valueOperation
   | valueOperation arithmeticOperatorAdd valueOperation
   | valueOperation relationalOperator valueOperation
   | valueOperation betweenOperator betweenBound AND betweenBound
   | unaryLogicalOperator valueOperation
   | valueOperation AND valueOperation
   | valueOperation OR valueOperation
   ;

// An operand of a value, with member access and indexing; an index is an expression
valueOperand:
     idOrConstant
   | variable
   | expString
   | expCall
   // Above valueArray, as in operand
   | LPAR value RPAR
   | valueArray
   | expInstance
   | valueOperand DOT identifier       // Member access
   | valueOperand LSBR expression RSBR // Indexing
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
   | betweenBound subtrahend                // As in expression
   ;

// A sign before a number is part of the constant, also with whitespace between them: `-1` is the number -1,
// not an operation on 1. So `-2 ^ 2` is read as `(-2) ^ 2` here; clause 16 makes it -4.
expConstant: (PLUS | MINUS)? NUMERIC_LITERAL UNIT? | NEGATIVE_NUMERIC_LITERAL UNIT? | HEX_LITERAL;

expString: CHARACTER_LITERAL;

///////////////////////////////
// Expressions: Instances
// A member of an instance is a value, wherever the instance is written, except a member without a name
// in parentheses, which is an expression, as an argument of a function call is: in `UnitPoint(x: 10 -4)`
// the member is a tuple, in `f(1 -4)` a subtraction. The coordinates of a WKT geometry are values:
// `POINT(10 -4)` is a point.

expInstance:
   identifier?
   LCBR
      propertyAssignmentInferredList?
      SEMI?
   RCBR |
   WKT_TYPE
   LPAR
      propertyAssignmentInferredList?
      SEMI?
   RPAR |
   functionName
   LPAR
      instanceArguments?
      SEMI?
   RPAR
   ;

instanceArgument:
     propertyAssignment
   | expression
   ;

instanceArguments:
     instanceArgument
   | instanceArguments SEMI instanceArgument
   | instanceArguments COMMA instanceArgument
   ;

lhValue:
     identifier
   | lhValue DOT identifier
   | lhValue LSBR expConstant RSBR ;

propertyAssignment:
   lhValue COLON value;

propertyAssignmentList:
     propertyAssignment
   | propertyAssignmentList SEMI propertyAssignment;

propertyAssignmentInferred:
     propertyAssignment
   | value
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

// An array in a value: its elements are values too
valueArray:
     LSBR valueElements? RSBR
   | LPAR valueElements? RPAR;

valueElements:
     value
   | valueElements COMMA value ;

///////////////////////////////
// Expressions: Function calls

expCall: functionName LPAR arguments? RPAR ;

// Any identifier but a WKT geometry type, which before parentheses is an instance (see expInstance)
functionName: IDENTIFIER | UNIT;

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
