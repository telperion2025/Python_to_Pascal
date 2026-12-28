// The C side of the Pascal unit MicroPyEngine. Part of Python_to_Pascal
// (MIT, see LICENSE); MicroPython itself is under LICENSE-micropython.txt.
//
// Rules of the boundary:
// - Every function here that can raise a Python exception catches it and
//   returns 1 with the exception in *out; 0 is success. So MicroPython's
//   non-local jumps never pass over Pascal code.
// - A callback returns 0, 1 (raise the exception in *out) or 2 (no such
//   operation, attribute or item). So a Pascal exception never passes over
//   C code; MicroPyEngine turns it into a Python one.
// - An object pointer is safe from the garbage collector while it is in a
//   local variable of a Pascal routine below pasmp_enter, because the
//   whole stack is searched. Anything kept longer needs pasmp_ref.
#ifndef PASMP_H
#define PASMP_H

#include <stddef.h>
#include <stdint.h>

typedef void *pobj;

enum {
    PK_NONE, PK_BOOL, PK_INT, PK_BIGINT, PK_FLOAT, PK_STR, PK_BYTES,
    PK_BYTEARRAY, PK_TUPLE, PK_LIST, PK_DICT, PK_NATIVE, PK_OTHER,
};

// what an object is; p and len are the text of a str, a big int or bytes,
// or the Pascal object of PK_NATIVE; len is also the number of items
typedef struct {
    int32_t kind;
    int32_t pad;
    int64_t i;
    double f;
    const char *p;
    size_t len;
} pas_info;

enum {
    PO_REPR, PO_STR, PO_LEN, PO_BOOL, PO_HASH, PO_INT, PO_FLOAT, PO_NEG,
    PO_POS, PO_ABS, PO_INVERT, PO_ITER, PO_NEXT, PO_GETITEM, PO_SETITEM,
    PO_DELITEM, PO_CONTAINS, PO_LT, PO_GT, PO_EQ, PO_LE, PO_GE, PO_OR,
    PO_XOR, PO_AND, PO_LSHIFT, PO_RSHIFT, PO_ADD, PO_SUB, PO_MUL,
    PO_MATMUL, PO_FLOORDIV, PO_TRUEDIV, PO_MOD, PO_POW, PO_DIVMOD,
    // + PO_REVERSED: the native object is the right operand
    PO_REVERSED = 64,
};

typedef struct {
    // a function (self NULL) or a method of a class
    int (*call)(int32_t func, void *self, size_t n_args, size_t n_kw,
        const pobj *args, pobj *out);
    // a new object of a class: *pas, whose reference passes to C; self is
    // the Python object that will hold it
    int (*make)(int32_t cls, pobj self, size_t n_args, size_t n_kw, const pobj *args,
        void **pas, pobj *out);
    int (*op)(int32_t op, void *pas, pobj a, pobj b, pobj *out);
    // store: 0 load, 1 store (value in *value), 2 delete
    int (*attr)(void *pas, const char *name, size_t len, int32_t store,
        pobj value, pobj *out);
    // the Python object of pas is gone
    void (*release)(void *pas);
    void (*write)(int32_t fd, const char *text, size_t len);
    // a line for input() without its end; 2 at the end of the input
    int (*readline)(const char **text, size_t *len, pobj *out);
    // 0 no such path, 1 a directory, 2 a file
    int (*stat)(const char *path);
    // the text of a module's file; it stays until the next call
    int (*load)(const char *path, const char **text, size_t *len, pobj *out);
    void *(*alloc)(size_t size);
    void (*dealloc)(void *p);
    // repr(value) as in CPython; the length, or 0 if it does not fit
    int (*float_repr)(double value, char *buf, int size);
} pas_callbacks;

int pasmp_init(const pas_callbacks *cb, void *heap, size_t size,
    size_t max_size, void *stack_top, size_t stack_limit);
void pasmp_deinit(void);
void pasmp_enter(void *stack_top, size_t stack_limit);
void pasmp_interrupt(void);
size_t pasmp_heap_used(void);
int pasmp_collect(pobj *out);
const char *pasmp_version(void);

// mode: 0 statements, 1 an expression, 2 as typed at a prompt;
// module: whose globals the code has
int pasmp_exec(const char *text, size_t len, const char *file, int32_t mode,
    pobj module, pobj *out);
// sys.path
int pasmp_set_path(pobj list, pobj *out);

// strong references that outlive a call
int pasmp_ref(pobj obj, int32_t *ref, pobj *out);
void pasmp_unref(int32_t ref);
pobj pasmp_deref(int32_t ref);

int pasmp_describe(pobj obj, pas_info *info, pobj *out);
pobj pasmp_item(pobj obj, size_t index);
int pasmp_dict_next(pobj obj, size_t *pos, pobj *key, pobj *value);

pobj pasmp_none(void);
pobj pasmp_bool(int32_t v);
int pasmp_new_int(int64_t v, pobj *out);
int pasmp_new_bigint(const char *digits, size_t len, pobj *out);
int pasmp_new_float(double v, pobj *out);
int pasmp_new_str(const char *p, size_t len, pobj *out);
int pasmp_new_bytes(const char *p, size_t len, int32_t is_array, pobj *out);
int pasmp_new_seq(size_t len, int32_t is_list, pobj *out);
void pasmp_set_item(pobj seq, size_t index, pobj item);
int pasmp_new_dict(size_t len, pobj *out);
int pasmp_dict_store(pobj dict, pobj key, pobj value, pobj *out);

int pasmp_builtin(const char *name, pobj *out);
pobj pasmp_main(void);
int pasmp_getattr(pobj obj, const char *name, pobj *out);
int pasmp_setattr(pobj obj, const char *name, pobj value, pobj *out);
int pasmp_getitem(pobj obj, pobj key, pobj *out);
// args is a list, kwargs a dict or NULL
int pasmp_call(pobj fun, pobj args, pobj kwargs, pobj *out);
int pasmp_iter(pobj obj, pobj *out);
int pasmp_next(pobj iter, pobj *out);   // 2 at the end
int pasmp_text(pobj obj, int32_t repr, pobj *out);
const char *pasmp_type_name(pobj obj);
int pasmp_is_exception(pobj obj, pobj type);
int pasmp_traceback(pobj exc, pobj *out);
int pasmp_callable(pobj obj);

int pasmp_new_module(const char *name, pobj *out);
int pasmp_new_func(int32_t func, const char *name, pobj cls, pobj *out);
// flags: 1 can be called, 2 can be iterated over, 4 can be made by a call
int pasmp_new_class(int32_t id, const char *name, int32_t flags, pobj *out);
int pasmp_class_add(pobj cls, const char *name, pobj value, pobj *out);
// the reference of pas passes to the object
int pasmp_new_native(pobj cls, void *pas, pobj *out);

#endif
