// The C side of the Pascal unit MicroPyEngine; pasmp.h has the rules.
// Part of Python_to_Pascal (MIT, see LICENSE).

#include <string.h>

#include "py/builtin.h"
#include "py/compile.h"
#include "py/gc.h"
#include "py/cstack.h"
#include "py/formatfloat.h"
#include "py/lexer.h"
#include "py/mperrno.h"
#include "py/mphal.h"
#include "py/objexcept.h"
#include "py/objfun.h"
#include "py/objlist.h"
#include "py/objmodule.h"
#include "py/objstr.h"
#include "py/objtuple.h"
#include "py/objtype.h"
#include "py/parse.h"
#include "py/parsenum.h"
#include "py/runtime.h"
#include "py/stream.h"
#include "shared/readline/readline.h"
#include "shared/runtime/gchelper.h"
#include "pasmp.h"

static pas_callbacks cb;

// ---- the boundary ----

// Windows wants xmm6 to xmm15 back as they were, which a non-local jump of
// MicroPython does not see to: every function called from Pascal keeps them.
#if defined(_WIN32) && defined(__x86_64__)
#define KEEP_REGS __asm volatile ("" ::: "xmm6", "xmm7", "xmm8", "xmm9", \
    "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15")
#else
#define KEEP_REGS (void)0
#endif

#define PROTECT_BEGIN \
    nlr_buf_t nlr; \
    KEEP_REGS; \
    if (nlr_push(&nlr) == 0) {
#define PROTECT_END \
        nlr_pop(); \
        return 0; \
    } \
    *out = nlr.ret_val; \
    return 1;

static MP_NORETURN void raise_obj(pobj exc) {
    nlr_raise(mp_make_raise_obj((mp_obj_t)exc));
}

// ---- memory ----

typedef struct _heap_area_t {
    struct _heap_area_t *prev, *next;
    size_t size;
    size_t pad;
} heap_area_t;

static heap_area_t *areas;
static size_t heap_total, heap_max;

void *pasmp_alloc_heap(size_t size) {
    heap_area_t *a = cb.alloc(size + sizeof(heap_area_t));
    if (a == NULL) {
        return NULL;
    }
    a->prev = NULL;
    a->next = areas;
    a->size = size;
    if (areas != NULL) {
        areas->prev = a;
    }
    areas = a;
    heap_total += size;
    return a + 1;
}

void pasmp_free_heap(void *p) {
    heap_area_t *a = (heap_area_t *)p - 1;
    if (a->prev != NULL) {
        a->prev->next = a->next;
    } else {
        areas = a->next;
    }
    if (a->next != NULL) {
        a->next->prev = a->prev;
    }
    heap_total -= a->size;
    cb.dealloc(a);
}

size_t gc_get_max_new_split(void) {
    return heap_max > heap_total ? heap_max - heap_total : 0;
}

void gc_collect(void) {
    gc_collect_start();
    gc_helper_collect_regs_and_stack();
    gc_collect_end();
}

size_t pasmp_heap_used(void) {
    gc_info_t info;
    gc_info(&info);
    return info.used;
}

int pasmp_collect(pobj *out) {
    PROTECT_BEGIN
    gc_collect();
    PROTECT_END
}

// ---- references of Pascal ----
// A slot of the table holds an object, or for a free one the number of the
// next free one as a small int, which the collector does not take for an
// object. Freeing a slot allocates nothing, so a finaliser may do it.

MP_REGISTER_ROOT_POINTER(mp_obj_t * pasmp_refs);

static int32_t refs_size, refs_free;

int pasmp_ref(pobj obj, int32_t *ref, pobj *out) {
    PROTECT_BEGIN
    if (refs_free < 0) {
        int32_t n = refs_size == 0 ? 64 : refs_size * 2;
        MP_STATE_VM(pasmp_refs) = m_renew(mp_obj_t, MP_STATE_VM(pasmp_refs), refs_size, n);
        for (int32_t i = refs_size; i < n; i++) {
            MP_STATE_VM(pasmp_refs)[i] = MP_OBJ_NEW_SMALL_INT(i + 1 < n ? i + 1 : -1);
        }
        refs_free = refs_size;
        refs_size = n;
    }
    int32_t r = refs_free;
    refs_free = (int32_t)MP_OBJ_SMALL_INT_VALUE(MP_STATE_VM(pasmp_refs)[r]);
    MP_STATE_VM(pasmp_refs)[r] = (mp_obj_t)obj;
    *ref = r;
    PROTECT_END
}

void pasmp_unref(int32_t ref) {
    MP_STATE_VM(pasmp_refs)[ref] = MP_OBJ_NEW_SMALL_INT(refs_free);
    refs_free = ref;
}

pobj pasmp_deref(int32_t ref) {
    return MP_STATE_VM(pasmp_refs)[ref];
}

// ---- start and end ----

void pasmp_enter(void *stack_top, size_t stack_limit) {
    mp_cstack_init_with_top(stack_top, stack_limit);
}

int pasmp_init(const pas_callbacks *callbacks, void *heap, size_t size,
    size_t max_size, void *stack_top, size_t stack_limit) {
    cb = *callbacks;
    areas = NULL;
    heap_total = size;
    heap_max = max_size;
    refs_size = 0;
    refs_free = -1;
    memset(&mp_state_ctx, 0, sizeof(mp_state_ctx));
    pasmp_enter(stack_top, stack_limit);
    nlr_buf_t nlr;
    KEEP_REGS;
    if (nlr_push(&nlr) == 0) {
        gc_init(heap, (uint8_t *)heap + size);
        mp_init();
        // nothing is read from the disk unless the program says where from
        mp_obj_list_init((mp_obj_list_t *)MP_OBJ_TO_PTR(mp_sys_path), 0);
        nlr_pop();
        return 0;
    }
    return 1;
}

void pasmp_deinit(void) {
    KEEP_REGS;
    gc_sweep_all();
    mp_deinit();
    while (areas != NULL) {
        pasmp_free_heap(areas + 1);
    }
}

void pasmp_interrupt(void) {
    mp_sched_keyboard_interrupt();
}

const char *pasmp_version(void) {
    return MICROPY_VERSION_STRING;
}

MP_NORETURN void nlr_jump_fail(void *val) {
    (void)val;
    static const char msg[] = "MicroPython: exception outside of any handler\n";
    cb.write(2, msg, sizeof(msg) - 1);
    __builtin_trap();
}

// ---- running code ----

int pasmp_exec(const char *text, size_t len, const char *file, int32_t mode,
    pobj module, pobj *out) {
    static const uint8_t kinds[] = {
        MP_PARSE_FILE_INPUT, MP_PARSE_EVAL_INPUT, MP_PARSE_SINGLE_INPUT
    };
    PROTECT_BEGIN
    mp_lexer_t *lex = mp_lexer_new_from_str_len(qstr_from_str(file), text, len, 0);
    if (!mp_obj_is_type((mp_obj_t)module, &mp_type_module)) {
        mp_raise_TypeError(MP_ERROR_TEXT("code runs in a module"));
    }
    mp_obj_dict_t *g = mp_obj_module_get_globals((mp_obj_t)module);
    *out = mp_parse_compile_execute(lex, kinds[mode], g, g);
    // an interrupt that came too late for the last statement
    mp_handle_pending(MP_HANDLE_PENDING_CALLBACKS_AND_EXCEPTIONS);
    PROTECT_END
}

int pasmp_set_path(pobj list, pobj *out) {
    PROTECT_BEGIN
    size_t len;
    mp_obj_t *items;
    mp_obj_list_get((mp_obj_t)list, &len, &items);
    mp_obj_list_init((mp_obj_list_t *)MP_OBJ_TO_PTR(mp_sys_path), 0);
    for (size_t i = 0; i < len; i++) {
        mp_obj_list_append(mp_sys_path, items[i]);
    }
    PROTECT_END
}

mp_import_stat_t mp_import_stat(const char *path) {
    switch (cb.stat(path)) {
        case 1:
            return MP_IMPORT_STAT_DIR;
        case 2:
            return MP_IMPORT_STAT_FILE;
        default:
            return MP_IMPORT_STAT_NO_EXIST;
    }
}

mp_lexer_t *mp_lexer_new_from_file(qstr filename) {
    const char *text;
    size_t len;
    pobj exc = NULL;
    switch (cb.load(qstr_str(filename), &text, &len, &exc)) {
        case 0:
            break;
        case 1:
            raise_obj(exc);
        default:
            mp_raise_OSError(MP_ENOENT);
    }
    // the parser may import nothing, but the text has to outlive the parser
    char *copy = m_new(char, len + 1);
    memcpy(copy, text, len);
    return mp_lexer_new_from_str_len(filename, copy, len, len + 1);
}

// ---- the standard streams ----

static const char *in_text;
static size_t in_len, in_pos;
static bool in_has;

// a line into the buffer; false at the end of the input
static bool in_fill(void) {
    if (in_has) {
        return true;
    }
    pobj exc = NULL;
    switch (cb.readline(&in_text, &in_len, &exc)) {
        case 0:
            in_pos = 0;
            in_has = true;
            return true;
        case 1:
            raise_obj(exc);
        default:
            return false;
    }
}

int pasmp_readline(vstr_t *line, const char *prompt) {
    (void)prompt;
    if (!in_fill()) {
        return CHAR_CTRL_D;
    }
    vstr_add_strn(line, in_text + in_pos, in_len - in_pos);
    in_has = false;
    return 0;
}

void pasmp_write(int fd, const char *str, size_t len) {
    cb.write(fd, str, len);
}

typedef struct _stdio_obj_t {
    mp_obj_base_t base;
    int fd;
} stdio_obj_t;

static void stdio_print(const mp_print_t *print, mp_obj_t self_in, mp_print_kind_t kind) {
    (void)kind;
    stdio_obj_t *self = MP_OBJ_TO_PTR(self_in);
    mp_printf(print, "<io.TextIOWrapper %d>", self->fd);
}

static mp_uint_t stdio_read(mp_obj_t self_in, void *buf, mp_uint_t size, int *errcode) {
    stdio_obj_t *self = MP_OBJ_TO_PTR(self_in);
    if (self->fd != 0) {
        *errcode = MP_EPERM;
        return MP_STREAM_ERROR;
    }
    mp_uint_t n = 0;
    while (n < size && in_fill()) {
        if (in_pos < in_len) {
            ((char *)buf)[n++] = in_text[in_pos++];
        } else {
            ((char *)buf)[n++] = '\n';
            in_has = false;
        }
    }
    return n;
}

static mp_uint_t stdio_write(mp_obj_t self_in, const void *buf, mp_uint_t size, int *errcode) {
    stdio_obj_t *self = MP_OBJ_TO_PTR(self_in);
    if (self->fd == 0) {
        *errcode = MP_EPERM;
        return MP_STREAM_ERROR;
    }
    cb.write(self->fd, buf, size);
    return size;
}

static mp_uint_t stdio_ioctl(mp_obj_t self_in, mp_uint_t request, uintptr_t arg, int *errcode) {
    (void)self_in;
    (void)arg;
    if (request == MP_STREAM_FLUSH || request == MP_STREAM_CLOSE) {
        return 0;
    }
    *errcode = MP_EINVAL;
    return MP_STREAM_ERROR;
}

static const mp_rom_map_elem_t stdio_locals_dict_table[] = {
    { MP_ROM_QSTR(MP_QSTR_read), MP_ROM_PTR(&mp_stream_read_obj) },
    { MP_ROM_QSTR(MP_QSTR_readline), MP_ROM_PTR(&mp_stream_unbuffered_readline_obj) },
    { MP_ROM_QSTR(MP_QSTR_readlines), MP_ROM_PTR(&mp_stream_unbuffered_readlines_obj) },
    { MP_ROM_QSTR(MP_QSTR_write), MP_ROM_PTR(&mp_stream_write_obj) },
    { MP_ROM_QSTR(MP_QSTR_flush), MP_ROM_PTR(&mp_stream_flush_obj) },
};
static MP_DEFINE_CONST_DICT(stdio_locals_dict, stdio_locals_dict_table);

static const mp_stream_p_t stdio_stream_p = {
    .read = stdio_read,
    .write = stdio_write,
    .ioctl = stdio_ioctl,
    .is_text = true,
};

static MP_DEFINE_CONST_OBJ_TYPE(
    stdio_type,
    MP_QSTR_TextIOWrapper,
    MP_TYPE_FLAG_ITER_IS_STREAM,
    print, stdio_print,
    protocol, &stdio_stream_p,
    locals_dict, &stdio_locals_dict
    );

const stdio_obj_t mp_sys_stdin_obj = {{&stdio_type}, 0};
const stdio_obj_t mp_sys_stdout_obj = {{&stdio_type}, 1};
const stdio_obj_t mp_sys_stderr_obj = {{&stdio_type}, 2};

mp_obj_t mp_builtin_open(size_t n_args, const mp_obj_t *args, mp_map_t *kwargs) {
    (void)n_args;
    (void)args;
    (void)kwargs;
    mp_raise_msg(&mp_type_OSError, MP_ERROR_TEXT("open() is not available: the program has not given this interpreter files"));
}
MP_DEFINE_CONST_FUN_OBJ_KW(mp_builtin_open_obj, 1, mp_builtin_open);

// ---- classes of Pascal ----

typedef struct _pas_class_t {
    mp_obj_full_type_t type;
    int32_t id;
    int32_t flags;
} pas_class_t;

typedef struct _pas_native_t {
    mp_obj_base_t base;
    void *pas;
} pas_native_t;

static void *native_pas(mp_obj_t self_in) {
    pas_native_t *self = MP_OBJ_TO_PTR(self_in);
    if (self->pas == NULL) {
        mp_raise_msg(&mp_type_RuntimeError, MP_ERROR_TEXT("the object is not there any more"));
    }
    return self->pas;
}

// MP_OBJ_NULL when the object has no such operation
static mp_obj_t native_op(int32_t op, mp_obj_t self_in, mp_obj_t a, mp_obj_t b) {
    pobj out = NULL;
    switch (cb.op(op, native_pas(self_in), a, b, &out)) {
        case 0:
            return (mp_obj_t)out;
        case 1:
            raise_obj(out);
        default:
            return MP_OBJ_NULL;
    }
}

static mp_obj_t native_del(mp_obj_t self_in) {
    pas_native_t *self = MP_OBJ_TO_PTR(self_in);
    void *pas = self->pas;
    if (pas != NULL) {
        self->pas = NULL;
        cb.release(pas);
    }
    return mp_const_none;
}
static MP_DEFINE_CONST_FUN_OBJ_1(native_del_obj, native_del);

static mp_obj_t native_make_new(const mp_obj_type_t *type, size_t n_args, size_t n_kw, const mp_obj_t *args) {
    const pas_class_t *cls = (const pas_class_t *)type;
    if (!(cls->flags & 4)) {
        mp_raise_msg_varg(&mp_type_TypeError, MP_ERROR_TEXT("cannot create '%q' instances"), (qstr)type->name);
    }
    pas_native_t *self = mp_obj_malloc_with_finaliser(pas_native_t, type);
    self->pas = NULL;
    pobj out = NULL;
    if (cb.make(cls->id, self, n_args, n_kw, (const pobj *)args, &self->pas, &out) != 0) {
        raise_obj(out);
    }
    return MP_OBJ_FROM_PTR(self);
}

static void native_print(const mp_print_t *print, mp_obj_t self_in, mp_print_kind_t kind) {
    mp_obj_t s = native_op(kind == PRINT_STR ? PO_STR : PO_REPR, self_in, NULL, NULL);
    if (s == MP_OBJ_NULL) {
        mp_printf(print, "<%q object at 0x%x>", (qstr)mp_obj_get_type(self_in)->name, (unsigned int)(uintptr_t)self_in);
    } else {
        mp_obj_print_helper(print, s, PRINT_STR);
    }
}

static mp_obj_t native_call(mp_obj_t self_in, size_t n_args, size_t n_kw, const mp_obj_t *args) {
    pobj out = NULL;
    if (cb.call(-1, native_pas(self_in), n_args, n_kw, (const pobj *)args, &out) != 0) {
        raise_obj(out);
    }
    return (mp_obj_t)out;
}

static mp_obj_t native_unary_op(mp_unary_op_t op, mp_obj_t self_in) {
    int32_t po;
    switch (op) {
        case MP_UNARY_OP_POSITIVE:
            po = PO_POS;
            break;
        case MP_UNARY_OP_NEGATIVE:
            po = PO_NEG;
            break;
        case MP_UNARY_OP_INVERT:
            po = PO_INVERT;
            break;
        case MP_UNARY_OP_BOOL:
            po = PO_BOOL;
            break;
        case MP_UNARY_OP_LEN:
            po = PO_LEN;
            break;
        case MP_UNARY_OP_ABS:
            po = PO_ABS;
            break;
        case MP_UNARY_OP_INT_MAYBE:
            po = PO_INT;
            break;
        case MP_UNARY_OP_FLOAT_MAYBE:
            po = PO_FLOAT;
            break;
        case MP_UNARY_OP_HASH: {
            mp_obj_t h = native_op(PO_HASH, self_in, NULL, NULL);
            if (h == MP_OBJ_NULL) {
                return MP_OBJ_NEW_SMALL_INT(((uintptr_t)MP_OBJ_TO_PTR(self_in)) >> 4);
            }
            if (mp_obj_is_small_int(h)) {
                return h;
            }
            // a small int, whatever the hash is
            return MP_OBJ_NEW_SMALL_INT(mp_obj_get_int_truncated(h) >> 2);
        }
        default:
            return MP_OBJ_NULL;
    }
    return native_op(po, self_in, NULL, NULL);
}

static mp_obj_t native_binary_op(mp_binary_op_t op, mp_obj_t lhs, mp_obj_t rhs) {
    static const uint8_t compare[] = { PO_LT, PO_GT, PO_EQ, PO_LE, PO_GE };
    int32_t po;
    if (op <= MP_BINARY_OP_MORE_EQUAL) {
        po = compare[op - MP_BINARY_OP_LESS];
    } else if (op >= MP_BINARY_OP_OR && op <= MP_BINARY_OP_DIVMOD) {
        po = PO_OR + (op - MP_BINARY_OP_OR);
    } else if (op >= MP_BINARY_OP_REVERSE_OR && op <= MP_BINARY_OP_REVERSE_POWER) {
        po = PO_REVERSED + PO_OR + (op - MP_BINARY_OP_REVERSE_OR);
    } else if (op == MP_BINARY_OP_CONTAINS) {
        po = PO_CONTAINS;
    } else {
        return MP_OBJ_NULL;
    }
    return native_op(po, lhs, rhs, NULL);
}

static void native_attr(mp_obj_t self_in, qstr attr, mp_obj_t *dest) {
    const mp_obj_type_t *type = mp_obj_get_type(self_in);
    int32_t store = 0;
    mp_obj_t value = MP_OBJ_NULL;
    if (dest[0] == MP_OBJ_NULL) {
        mp_map_t *locals = &MP_OBJ_TYPE_GET_SLOT(type, locals_dict)->map;
        if (mp_map_lookup(locals, MP_OBJ_NEW_QSTR(attr), MP_MAP_LOOKUP) != NULL) {
            dest[1] = MP_OBJ_SENTINEL;
            return;
        }
    } else {
        value = dest[1];
        store = value == MP_OBJ_NULL ? 2 : 1;
    }
    size_t len;
    const char *name = (const char *)qstr_data(attr, &len);
    pobj out = NULL;
    switch (cb.attr(native_pas(self_in), name, len, store, value, &out)) {
        case 0:
            dest[0] = store == 0 ? (mp_obj_t)out : MP_OBJ_NULL;
            break;
        case 1:
            raise_obj(out);
        default:
            break;
    }
}

static mp_obj_t native_subscr(mp_obj_t self_in, mp_obj_t index, mp_obj_t value) {
    if (value == MP_OBJ_SENTINEL) {
        return native_op(PO_GETITEM, self_in, index, NULL);
    }
    mp_obj_t r = value == MP_OBJ_NULL ? native_op(PO_DELITEM, self_in, index, NULL)
        : native_op(PO_SETITEM, self_in, index, value);
    return r == MP_OBJ_NULL ? r : mp_const_none;
}

static mp_obj_t native_getiter(mp_obj_t self_in, mp_obj_iter_buf_t *iter_buf) {
    (void)iter_buf;
    mp_obj_t r = native_op(PO_ITER, self_in, NULL, NULL);
    if (r == MP_OBJ_NULL || r == self_in) {
        return self_in;
    }
    // Iter may give a list or another object to go through
    return mp_getiter(r, NULL);
}

static mp_obj_t native_iternext(mp_obj_t self_in) {
    mp_obj_t r = native_op(PO_NEXT, self_in, NULL, NULL);
    return r == MP_OBJ_NULL ? MP_OBJ_STOP_ITERATION : r;
}

static const mp_getiter_iternext_custom_t native_iter = { native_getiter, native_iternext };

int pasmp_new_class(int32_t id, const char *name, int32_t flags, pobj *out) {
    PROTECT_BEGIN
    qstr q = qstr_from_str(name);
    if (q > 0xffff) {
        mp_raise_msg(&mp_type_RuntimeError, MP_ERROR_TEXT("too many names for a new class"));
    }
    pas_class_t *cls = m_new0(pas_class_t, 1);
    mp_obj_type_t *t = (mp_obj_type_t *)&cls->type;
    cls->id = id;
    cls->flags = flags;
    t->base.type = &mp_type_type;
    t->name = q;
    t->flags = MP_TYPE_FLAG_EQ_CHECKS_OTHER_TYPE | MP_TYPE_FLAG_EQ_NOT_REFLEXIVE;
    MP_OBJ_TYPE_SET_SLOT(t, make_new, native_make_new, 0);
    MP_OBJ_TYPE_SET_SLOT(t, print, native_print, 1);
    MP_OBJ_TYPE_SET_SLOT(t, unary_op, native_unary_op, 2);
    MP_OBJ_TYPE_SET_SLOT(t, binary_op, native_binary_op, 3);
    MP_OBJ_TYPE_SET_SLOT(t, attr, native_attr, 4);
    MP_OBJ_TYPE_SET_SLOT(t, subscr, native_subscr, 5);
    mp_obj_t locals = mp_obj_new_dict(8);
    MP_OBJ_TYPE_SET_SLOT(t, locals_dict, MP_OBJ_TO_PTR(locals), 6);
    int slot = 7;
    if (flags & 1) {
        MP_OBJ_TYPE_SET_SLOT(t, call, native_call, slot);
        slot++;
    }
    if (flags & 2) {
        t->flags |= MP_TYPE_FLAG_ITER_IS_CUSTOM;
        MP_OBJ_TYPE_SET_SLOT(t, iter, &native_iter, slot);
    }
    mp_obj_dict_store(locals, MP_OBJ_NEW_QSTR(MP_QSTR___del__), MP_OBJ_FROM_PTR(&native_del_obj));
    *out = cls;
    PROTECT_END
}

int pasmp_class_add(pobj cls, const char *name, pobj value, pobj *out) {
    PROTECT_BEGIN
    mp_obj_type_t *t = MP_OBJ_TO_PTR((mp_obj_t)cls);
    mp_obj_dict_store(MP_OBJ_FROM_PTR(MP_OBJ_TYPE_GET_SLOT(t, locals_dict)),
        MP_OBJ_NEW_QSTR(qstr_from_str(name)), (mp_obj_t)value);
    PROTECT_END
}

int pasmp_new_native(pobj cls, void *pas, pobj *out) {
    PROTECT_BEGIN
    pas_native_t *self = mp_obj_malloc_with_finaliser(pas_native_t, (const mp_obj_type_t *)cls);
    self->pas = pas;
    *out = self;
    PROTECT_END
}

// ---- functions of Pascal ----

typedef struct _pas_func_t {
    mp_obj_base_t base;
    int32_t func;
    qstr name;
    // the class of a method, or MP_OBJ_NULL
    mp_obj_t cls;
} pas_func_t;

static void func_print(const mp_print_t *print, mp_obj_t self_in, mp_print_kind_t kind) {
    (void)kind;
    pas_func_t *self = MP_OBJ_TO_PTR(self_in);
    mp_printf(print, "<function %q>", self->name);
}

static mp_obj_t func_call(mp_obj_t self_in, size_t n_args, size_t n_kw, const mp_obj_t *args) {
    pas_func_t *self = MP_OBJ_TO_PTR(self_in);
    void *pas = NULL;
    if (self->cls != MP_OBJ_NULL) {
        mp_obj_t o = n_args == 0 ? MP_OBJ_NULL : mp_obj_cast_to_native_base(args[0], self->cls);
        if (o == MP_OBJ_NULL || !mp_obj_is_obj(o) || mp_obj_get_type(o) != MP_OBJ_TO_PTR(self->cls)) {
            mp_raise_msg_varg(&mp_type_TypeError, MP_ERROR_TEXT("%q() needs a '%q' object"),
                self->name, (qstr)((mp_obj_type_t *)MP_OBJ_TO_PTR(self->cls))->name);
        }
        pas = native_pas(o);
        n_args--;
        args++;
    }
    pobj out = NULL;
    if (cb.call(self->func, pas, n_args, n_kw, (const pobj *)args, &out) != 0) {
        raise_obj(out);
    }
    return (mp_obj_t)out;
}

static void func_attr(mp_obj_t self_in, qstr attr, mp_obj_t *dest) {
    pas_func_t *self = MP_OBJ_TO_PTR(self_in);
    if (dest[0] == MP_OBJ_NULL && attr == MP_QSTR___name__) {
        dest[0] = MP_OBJ_NEW_QSTR(self->name);
    }
}

static MP_DEFINE_CONST_OBJ_TYPE(
    pas_func_type, MP_QSTR_function, MP_TYPE_FLAG_NONE,
    print, func_print, call, func_call, attr, func_attr);
static MP_DEFINE_CONST_OBJ_TYPE(
    pas_method_type, MP_QSTR_function, MP_TYPE_FLAG_BINDS_SELF,
    print, func_print, call, func_call, attr, func_attr);

int pasmp_new_func(int32_t func, const char *name, pobj cls, pobj *out) {
    PROTECT_BEGIN
    pas_func_t *f = mp_obj_malloc(pas_func_t, cls == NULL ? &pas_func_type : &pas_method_type);
    f->func = func;
    f->name = qstr_from_str(name);
    f->cls = (mp_obj_t)cls;
    *out = f;
    PROTECT_END
}

// ---- called from the core: core.patch puts the calls there ----

static bool class_of_program(const mp_obj_type_t *t) {
    return mp_obj_is_instance_type(t)
           || MP_OBJ_TYPE_GET_SLOT_OR_NULL(t, binary_op) == native_binary_op;
}

// obj.__format__(spec) for str.format and f-strings, or MP_OBJ_NULL
mp_obj_t pasmp_format(mp_obj_t obj, const char *spec, size_t len) {
    if (!class_of_program(mp_obj_get_type(obj))) {
        return MP_OBJ_NULL;
    }
    mp_obj_t dest[3];
    mp_load_method_maybe(obj, MP_QSTR___format__, dest);
    if (dest[0] == MP_OBJ_NULL) {
        return MP_OBJ_NULL;
    }
    dest[2] = mp_obj_new_str(spec, len);
    return mp_call_method_n_kw(1, 0, dest);
}

// lhs < rhs as rhs > lhs, and so on, or MP_OBJ_NULL
mp_obj_t pasmp_reflected(mp_binary_op_t op, mp_obj_t lhs, mp_obj_t rhs) {
    const mp_obj_type_t *t = mp_obj_get_type(rhs);
    if (!class_of_program(t)) {
        return MP_OBJ_NULL;
    }
    switch (op) {
        case MP_BINARY_OP_LESS:
            op = MP_BINARY_OP_MORE;
            break;
        case MP_BINARY_OP_MORE:
            op = MP_BINARY_OP_LESS;
            break;
        case MP_BINARY_OP_LESS_EQUAL:
            op = MP_BINARY_OP_MORE_EQUAL;
            break;
        default:
            op = MP_BINARY_OP_LESS_EQUAL;
            break;
    }
    return MP_OBJ_TYPE_GET_SLOT(t, binary_op)(op, rhs, lhs);
}

// The core allows one built-in class among all the bases of a class. More
// than one do no harm when all are exceptions, which have the same data.
bool pasmp_exceptions_only(const mp_obj_type_t *t) {
    if (mp_obj_is_native_type(t)) {
        return mp_obj_is_subclass_fast(MP_OBJ_FROM_PTR(t),
            MP_OBJ_FROM_PTR(&mp_type_BaseException));
    }
    const void *parent = MP_OBJ_TYPE_GET_SLOT_OR_NULL(t, parent);
    if (parent == NULL) {
        return true;
    }
    if (((mp_obj_base_t *)parent)->type != &mp_type_tuple) {
        return pasmp_exceptions_only(parent);
    }
    const mp_obj_tuple_t *bases = parent;
    for (size_t i = 0; i < bases->len; i++) {
        if (!pasmp_exceptions_only(MP_OBJ_TO_PTR(bases->items[i]))) {
            return false;
        }
    }
    return true;
}

// takes the place of mp_format_float in mpprint.c
int port_format_float(mp_float_t f, char *buf, size_t size, char fmt, int prec, char sign) {
    if (prec == MP_FLOAT_REPR_PREC && fmt == 'g' && sign == '\0') {
        int len = cb.float_repr(f, buf, size);
        if (len > 0) {
            return len;
        }
    }
    return mp_format_float(f, buf, size, fmt, prec, sign);
}

// __import__: with an empty sys.path the core looks only at its own modules,
// so the ones that the program made are found here.
mp_obj_t pasmp_import(size_t n_args, const mp_obj_t *args) {
    if (n_args < 5 || args[4] == MP_OBJ_NEW_SMALL_INT(0)) {
        mp_map_t *loaded = &MP_STATE_VM(mp_loaded_modules_dict).map;
        size_t len;
        const char *name = mp_obj_str_get_data(args[0], &len);
        bool whole = n_args >= 4 && args[3] != mp_const_none;
        const char *dot = memchr(name, '.', len);
        mp_map_elem_t *full = mp_map_lookup(loaded,
            MP_OBJ_NEW_QSTR(qstr_from_strn(name, len)), MP_MAP_LOOKUP);
        if (full != NULL && dot != NULL && !whole) {
            // "import a.b" gives a
            full = mp_map_lookup(loaded,
                MP_OBJ_NEW_QSTR(qstr_from_strn(name, dot - name)), MP_MAP_LOOKUP);
        }
        if (full != NULL) {
            return full->value;
        }
    }
    return mp_builtin___import___default(n_args, args);
}

int pasmp_new_module(const char *name, pobj *out) {
    PROTECT_BEGIN
    qstr q = qstr_from_str(name);
    // a module of the core gets the new names too
    mp_obj_t m = mp_module_get_builtin(q, false);
    if (m == MP_OBJ_NULL) {
        m = mp_module_get_builtin(q, true);
    }
    if (m == MP_OBJ_NULL) {
        m = mp_obj_new_module(q);
    } else if (mp_obj_is_type(m, &mp_type_module) && q != MP_QSTR_builtins && q != MP_QSTR_sys) {
        // it is constant: a module with the same names takes its place
        mp_map_t *names = &mp_obj_module_get_globals(m)->map;
        mp_obj_t fresh = mp_obj_new_module(q);
        for (size_t i = 0; i < names->alloc; i++) {
            if (mp_map_slot_is_filled(names, i)) {
                mp_store_attr(fresh, MP_OBJ_QSTR_VALUE(names->table[i].key), names->table[i].value);
            }
        }
        m = fresh;
    }
    const char *dot = NULL;
    for (const char *p = name; *p; p++) {
        if (*p == '.') {
            dot = p;
        }
    }
    if (dot != NULL) {
        // the attribute of the module that it is in
        mp_map_elem_t *outer = mp_map_lookup(&MP_STATE_VM(mp_loaded_modules_dict).map,
            MP_OBJ_NEW_QSTR(qstr_from_strn(name, dot - name)), MP_MAP_LOOKUP);
        if (outer != NULL) {
            mp_store_attr(outer->value, qstr_from_str(dot + 1), m);
        }
    }
    *out = m;
    PROTECT_END
}

// ---- values ----

int pasmp_describe(pobj o, pas_info *info, pobj *out) {
    mp_obj_t obj = (mp_obj_t)o;
    memset(info, 0, sizeof(*info));
    PROTECT_BEGIN
    if (obj == mp_const_none) {
        info->kind = PK_NONE;
    } else if (mp_obj_is_bool(obj)) {
        info->kind = PK_BOOL;
        info->i = obj == mp_const_true;
    } else if (mp_obj_is_small_int(obj)) {
        info->kind = PK_INT;
        info->i = MP_OBJ_SMALL_INT_VALUE(obj);
    } else if (mp_obj_is_exact_type(obj, &mp_type_int)) {
        // the text decides whether it is one for Int64
        info->kind = PK_BIGINT;
        mp_obj_t s = mp_obj_str_make_new(&mp_type_str, 1, 0, &obj);
        info->p = mp_obj_str_get_data(s, &info->len);
    } else if (mp_obj_is_float(obj)) {
        info->kind = PK_FLOAT;
        info->f = mp_obj_get_float(obj);
    } else if (mp_obj_is_str(obj)) {
        info->kind = PK_STR;
        info->p = mp_obj_str_get_data(obj, &info->len);
    } else if (mp_obj_is_type(obj, &mp_type_bytes)) {
        info->kind = PK_BYTES;
        info->p = mp_obj_str_get_data(obj, &info->len);
    } else if (mp_obj_is_type(obj, &mp_type_bytearray)) {
        mp_buffer_info_t buf;
        mp_get_buffer_raise(obj, &buf, MP_BUFFER_READ);
        info->kind = PK_BYTEARRAY;
        info->p = buf.buf;
        info->len = buf.len;
    } else if (mp_obj_is_type(obj, &mp_type_tuple)) {
        mp_obj_t *items;
        info->kind = PK_TUPLE;
        mp_obj_tuple_get(obj, &info->len, &items);
    } else if (mp_obj_is_type(obj, &mp_type_list)) {
        mp_obj_t *items;
        info->kind = PK_LIST;
        mp_obj_list_get(obj, &info->len, &items);
    } else if (mp_obj_is_dict_or_ordereddict(obj)) {
        info->kind = PK_DICT;
        info->len = mp_obj_dict_len(obj);
    } else {
        info->kind = PK_OTHER;
        if (!mp_obj_is_obj(obj)) {
            // an immediate object of another kind
        } else if (MP_OBJ_TYPE_GET_SLOT_OR_NULL(mp_obj_get_type(obj), make_new) == native_make_new) {
            info->kind = PK_NATIVE;
            info->p = native_pas(obj);
        }
    }
    PROTECT_END
}

// index has to be in range, for a list too, which other code may change
pobj pasmp_item(pobj obj, size_t index) {
    size_t len;
    mp_obj_t *items;
    if (mp_obj_is_type((mp_obj_t)obj, &mp_type_list)) {
        mp_obj_list_get((mp_obj_t)obj, &len, &items);
    } else {
        mp_obj_tuple_get((mp_obj_t)obj, &len, &items);
    }
    return index < len ? items[index] : NULL;
}

int pasmp_dict_next(pobj obj, size_t *pos, pobj *key, pobj *value) {
    mp_map_t *map = mp_obj_dict_get_map((mp_obj_t)obj);
    for (; *pos < map->alloc; (*pos)++) {
        if (mp_map_slot_is_filled(map, *pos)) {
            *key = map->table[*pos].key;
            *value = map->table[*pos].value;
            (*pos)++;
            return 1;
        }
    }
    return 0;
}

pobj pasmp_none(void) {
    return mp_const_none;
}

pobj pasmp_bool(int32_t v) {
    return mp_obj_new_bool(v);
}

int pasmp_new_int(int64_t v, pobj *out) {
    PROTECT_BEGIN
    *out = mp_obj_new_int(v);
    PROTECT_END
}

int pasmp_new_bigint(const char *digits, size_t len, pobj *out) {
    PROTECT_BEGIN
    *out = mp_parse_num_integer(digits, len, 10, NULL);
    PROTECT_END
}

int pasmp_new_float(double v, pobj *out) {
    PROTECT_BEGIN
    *out = mp_obj_new_float(v);
    PROTECT_END
}

int pasmp_new_str(const char *p, size_t len, pobj *out) {
    PROTECT_BEGIN
    // UnicodeError for a string that is not UTF-8
    *out = mp_obj_new_str(p, len);
    PROTECT_END
}

int pasmp_new_bytes(const char *p, size_t len, int32_t is_array, pobj *out) {
    PROTECT_BEGIN
    *out = is_array ? mp_obj_new_bytearray(len, p) : mp_obj_new_bytes((const byte *)p, len);
    PROTECT_END
}

int pasmp_new_seq(size_t len, int32_t is_list, pobj *out) {
    PROTECT_BEGIN
    mp_obj_t seq = is_list ? mp_obj_new_list(len, NULL) : mp_obj_new_tuple(len, NULL);
    for (size_t i = 0; i < len; i++) {
        pasmp_set_item(seq, i, mp_const_none);
    }
    *out = seq;
    PROTECT_END
}

void pasmp_set_item(pobj seq, size_t index, pobj item) {
    size_t len;
    mp_obj_t *items;
    if (mp_obj_is_type((mp_obj_t)seq, &mp_type_list)) {
        mp_obj_list_get((mp_obj_t)seq, &len, &items);
    } else if (seq == mp_const_empty_tuple) {
        return;
    } else {
        mp_obj_tuple_get((mp_obj_t)seq, &len, &items);
    }
    items[index] = (mp_obj_t)item;
}

int pasmp_new_dict(size_t len, pobj *out) {
    PROTECT_BEGIN
    *out = mp_obj_new_dict(len);
    PROTECT_END
}

int pasmp_dict_store(pobj dict, pobj key, pobj value, pobj *out) {
    PROTECT_BEGIN
    mp_obj_dict_store((mp_obj_t)dict, (mp_obj_t)key, (mp_obj_t)value);
    PROTECT_END
}

// ---- objects ----

int pasmp_builtin(const char *name, pobj *out) {
    PROTECT_BEGIN
    *out = mp_load_attr(MP_OBJ_FROM_PTR(&mp_module_builtins), qstr_from_str(name));
    PROTECT_END
}

// the module __main__, whose attributes are the globals of the programs
pobj pasmp_main(void) {
    return (pobj)&mp_module___main__;
}

int pasmp_getattr(pobj obj, const char *name, pobj *out) {
    PROTECT_BEGIN
    *out = mp_load_attr((mp_obj_t)obj, qstr_from_str(name));
    PROTECT_END
}

int pasmp_setattr(pobj obj, const char *name, pobj value, pobj *out) {
    PROTECT_BEGIN
    mp_store_attr((mp_obj_t)obj, qstr_from_str(name), (mp_obj_t)value);
    PROTECT_END
}

int pasmp_getitem(pobj obj, pobj key, pobj *out) {
    PROTECT_BEGIN
    *out = mp_obj_subscr((mp_obj_t)obj, (mp_obj_t)key, MP_OBJ_SENTINEL);
    PROTECT_END
}

int pasmp_call(pobj fun, pobj args, pobj kwargs, pobj *out) {
    PROTECT_BEGIN
    size_t n_args, n_kw = 0;
    mp_obj_t *items;
    mp_obj_list_get((mp_obj_t)args, &n_args, &items);
    if (kwargs != NULL) {
        n_kw = mp_obj_dict_len((mp_obj_t)kwargs);
    }
    mp_obj_t *all = m_new(mp_obj_t, n_args + 2 * n_kw + 1);
    memcpy(all, items, n_args * sizeof(mp_obj_t));
    if (n_kw != 0) {
        size_t pos = 0, n = n_args;
        pobj k, v;
        while (pasmp_dict_next(kwargs, &pos, &k, &v)) {
            all[n++] = MP_OBJ_NEW_QSTR(mp_obj_str_get_qstr((mp_obj_t)k));
            all[n++] = (mp_obj_t)v;
        }
    }
    *out = mp_call_function_n_kw((mp_obj_t)fun, n_args, n_kw, all);
    m_del(mp_obj_t, all, n_args + 2 * n_kw + 1);
    PROTECT_END
}

int pasmp_iter(pobj obj, pobj *out) {
    PROTECT_BEGIN
    *out = mp_getiter((mp_obj_t)obj, NULL);
    PROTECT_END
}

int pasmp_next(pobj iter, pobj *out) {
    int end = 0;
    nlr_buf_t nlr;
    KEEP_REGS;
    if (nlr_push(&nlr) == 0) {
        mp_obj_t r = mp_iternext((mp_obj_t)iter);
        if (r == MP_OBJ_STOP_ITERATION) {
            end = 2;
        } else {
            *out = r;
        }
        nlr_pop();
        return end;
    }
    *out = nlr.ret_val;
    return 1;
}

int pasmp_text(pobj obj, int32_t repr, pobj *out) {
    PROTECT_BEGIN
    vstr_t vstr;
    mp_print_t print;
    vstr_init_print(&vstr, 16, &print);
    mp_obj_print_helper(&print, (mp_obj_t)obj, repr ? PRINT_REPR : PRINT_STR);
    *out = mp_obj_new_str_from_utf8_vstr(&vstr);
    PROTECT_END
}

const char *pasmp_type_name(pobj obj) {
    return mp_obj_get_type_str((mp_obj_t)obj);
}

int pasmp_is_exception(pobj obj, pobj type) {
    return mp_obj_is_subclass_fast(MP_OBJ_FROM_PTR(mp_obj_get_type((mp_obj_t)obj)), (mp_obj_t)type);
}

int pasmp_traceback(pobj exc, pobj *out) {
    PROTECT_BEGIN
    vstr_t vstr;
    mp_print_t print;
    vstr_init_print(&vstr, 64, &print);
    mp_obj_print_exception(&print, (mp_obj_t)exc);
    *out = mp_obj_new_str_from_utf8_vstr(&vstr);
    PROTECT_END
}

int pasmp_callable(pobj obj) {
    return mp_obj_is_callable((mp_obj_t)obj);
}
