"""Writes the word lists of FakerX, and what Faker 40.83 makes with fixed seeds.

Writes units/extras/FakerX/fakerx_data.inc and fakerx_goldens.inc.

Usage: python3.12 src/fakerx_data.py   (needs Faker)
"""

from datetime import date, datetime
from pathlib import Path

from faker import Faker
from faker.utils.datasets import add_ordereddicts

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' / 'FakerX')

# formatter, provider module, attribute
LISTS = [(name, 'person', name + 's') for name in (
    'first_name', 'first_name_male', 'first_name_female',
    'first_name_nonbinary', 'last_name', 'language_name')]
LISTS = [(n, p, {'first_name_male': 'first_names_male',
                 'first_name_female': 'first_names_female',
                 'first_name_nonbinary': 'first_names_nonbinary'}.get(n, a))
         for n, p, a in LISTS]
for sex in ('male', 'female', 'nonbinary'):
    LISTS += [('prefix_' + sex, 'person', 'prefixes_' + sex),
              ('suffix_' + sex, 'person', 'suffixes_' + sex),
              ('format:name_' + sex, 'person', 'formats_' + sex)]
LISTS += [
    ('format:name', 'person', 'formats'),
    ('city_prefix', 'address', 'city_prefixes'),
    ('city_suffix', 'address', 'city_suffixes'),
    ('street_suffix', 'address', 'street_suffixes'),
    ('number:building_number', 'address', 'building_number_formats'),
    ('number:secondary_address', 'address', 'secondary_address_formats'),
    ('state', 'address', 'states'),
    ('state_abbr', 'address', 'known_usps_abbr'),
    ('country', 'address', 'countries'),
    ('country_code', 'address', 'alpha_2_country_codes'),
    ('military_ship', 'address', 'military_ship_prefix'),
    ('military_state', 'address', 'military_state_abbr'),
    ('format:city', 'address', 'city_formats'),
    ('format:street_name', 'address', 'street_name_formats'),
    ('format:street_address', 'address', 'street_address_formats'),
    ('format:address', 'address', 'address_formats'),
    ('format:company', 'company', 'formats'),
    ('company_suffix', 'company', 'company_suffixes'),
    ('job', 'job', 'jobs'),
    ('number:phone_number', 'phone_number', 'formats'),
    ('number:basic_phone_number', 'phone_number', 'basic_formats'),
    ('number:msisdn', 'phone_number', 'msisdn_formats'),
    ('country_calling_code', 'phone_number', 'country_calling_codes'),
    ('safe_domain_name', 'internet', 'safe_domain_names'),
    ('free_email_domain', 'internet', 'free_email_domains'),
    ('tld', 'internet', 'tlds'),
    ('hostname_prefix', 'internet', 'hostname_prefixes'),
    ('format:email', 'internet', 'email_formats'),
    ('format:user_name', 'internet', 'user_name_formats'),
    ('format:url', 'internet', 'url_formats'),
    ('http_method', 'internet', 'http_methods'),
    ('uri_page', 'internet', 'uri_pages'),
    ('uri_path', 'internet', 'uri_paths'),
    ('uri_extension', 'internet', 'uri_extensions'),
    ('word', 'lorem', 'word_list'),
    ('color_name', 'color', 'all_colors'),
    ('safe_color_name', 'color', 'safe_colors'),
]


def by_name(fake):
    out = {}
    for provider in fake.factories[0].providers:
        out[type(provider).__module__.split('.')[2]] = provider
    return out


def lists(fake):
    providers = by_name(fake)
    out = []
    for name, provider, attribute in LISTS:
        values = getattr(providers[provider], attribute)
        weights = None
        if isinstance(values, dict):
            if name != 'color_name':
                weights = list(values.values())
            values = values.keys()
        out.append((name, [str(v) for v in values], weights))
    person = providers['person']
    for name, kind in (('prefix', 'prefixes_'), ('suffix', 'suffixes_')):
        values = add_ordereddicts(*(getattr(person, kind + sex)
                                    for sex in ('male', 'female', 'nonbinary')))
        out.append((name, list(values), list(values.values())))
    company = providers['company']
    for i, words in enumerate(company.catch_phrase_words):
        out.append(('catch%d' % i, list(words), None))
    for i, words in enumerate(company.bsWords):
        out.append(('bs%d' % i, list(words), None))
    return out


def data(fake):
    rows = []
    for name, values, weights in lists(fake):
        assert not any('|' in v or '~' in v for v in values)
        if weights:
            values = ['%s~%r' % (v, float(w)) for v, w in zip(values, weights)]
        rows.append("    (Name: '%s'; Weighted: %s; Items:\n    %s)" % (
            name, 'True' if weights else 'False', pas('|'.join(values))))
    codes = by_name(fake)['address'].states_postcode
    text = ('{ Word lists of Faker 40.83.0 for the locale en_US, copyright (c)\n'
            '  2012 Daniele Faraglia, MIT licence. Written by '
            'src/fakerx_data.py. }\n'
            'const\n  FAKER_LISTS: array[0..%d] of TFakerData = (\n%s\n  );\n'
            % (len(rows) - 1, ',\n'.join(rows)))
    text += '  FAKER_POSTCODES: string =\n    %s;\n' % pas(
        '|'.join('%s~%d~%d' % (k, *v) for k, v in codes.items()))
    (OUT / 'fakerx_data.inc').write_text(text)


SIMPLE = '''name name_male name_female name_nonbinary first_name first_name_male
first_name_female first_name_nonbinary last_name prefix prefix_male
prefix_female suffix language_name address street_address street_name city
city_suffix state state_abbr postcode zipcode zipcode_plus4 country country_code
building_number secondary_address military_apo military_dpo company
company_suffix catch_phrase bs job phone_number basic_phone_number msisdn
country_calling_code user_name email safe_email free_email company_email
ascii_email domain_name domain_word hostname tld url uri uri_path http_method
mac_address port_number word sentence paragraph text color_name safe_color_name
hex_color rgb_color uuid4 password random_digit random_int random_number
random_letter slug postcode_in_state'''.split()


def goldens():
    fake = Faker('en_US')
    rows = []
    for k, name in enumerate(SIMPLE):
        for seed in (0, 42 + k):
            fake.seed_instance(seed)
            got = [str(getattr(fake, name)()) for _ in range(4)]
            rows.append((name, seed, '|'.join(got)))
    calls = {
        'words5': lambda: ' '.join(fake.words(5)),
        'words4u': lambda: ' '.join(fake.words(4, unique=True)),
        'sentence10': lambda: fake.sentence(10, variable_nb_words=False),
        'text20': lambda: fake.text(20), 'text80': lambda: fake.text(80),
        'text500': lambda: fake.text(500),
        'paragraphs2': lambda: '/'.join(fake.paragraphs(2)),
        'int5': lambda: str(fake.random_int(10, 90, 5)),
        'number3': lambda: str(fake.random_number(3, True)),
        'bothify': lambda: fake.bothify('??-## %$!@ x'),
        'hexify': lambda: fake.hexify('^^^^-^^', upper=True),
        'boolean': lambda: str(fake.boolean(25)),
        'emailat': lambda: fake.email(domain='shop.test'),
        'emailany': lambda: fake.email(safe=False),
        'password20': lambda: fake.password(20, special_chars=False),
        'elements': lambda: ''.join(fake.random_elements('abcdef', length=4)),
        'sample': lambda: ''.join(fake.random_sample('abcdef', length=4)),
        'date': lambda: str(fake.date_between_dates(date(2020, 1, 1),
                                                    date(2025, 12, 31))),
        'datetime': lambda: str(fake.date_time_between(
            datetime(2024, 1, 1), datetime(2024, 1, 3)).replace(microsecond=0)),
        'parse': lambda: fake.parse('{{last_name}}, {{first_name}}: {{job}}'),
        'domain2': lambda: fake.domain_name(2),
    }
    for k, (name, call) in enumerate(calls.items()):
        for seed in (1, 77 + k):
            fake.seed_instance(seed)
            rows.append((name, seed, '|'.join(call() for _ in range(4))))
    fake.seed_instance(5)
    rows.append(('unique', 5, '|'.join(fake.unique.city_prefix()
                                       for _ in range(7))))
    fake.seed_instance('text seed')
    rows.append(('text seed', 0, '|'.join(fake.name() for _ in range(4))))
    text = ('{ Written by src/fakerx_data.py with Faker 40.83.0. }\n'
            'const\n  FAKER_GOLDENS: array[0..%d] of record\n'
            '    Name: string;\n    Seed: Integer;\n    Want: string;\n'
            '  end = (\n%s\n  );\n' % (len(rows) - 1, ',\n'.join(
                "    (Name: '%s'; Seed: %d; Want:\n    %s)" % (n, s, pas(w))
                for n, s, w in rows)))
    (OUT / 'fakerx_goldens.inc').write_text(text)


if __name__ == '__main__':
    data(Faker('en_US'))
    goldens()
