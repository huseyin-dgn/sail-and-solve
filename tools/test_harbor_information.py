"""Content contract regressions: reject incomplete, copied or unsourced entries."""
import copy
import json
import unittest
from build_harbor_information import CONTENT, render, validate


class HarborInformationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog=json.loads((CONTENT/'catalog.json').read_text(encoding='utf8'))
        cls.data=json.loads((CONTENT/'harbor_information.json').read_text(encoding='utf8'))

    def test_complete_localized_catalog(self):
        validate(self.data,self.catalog)
        self.assertEqual(len(self.data['ports']),332)
        self.assertIn('JourneyHarborInformation',render(self.data,self.catalog))

    def test_reject_partial_coverage(self):
        data=copy.deepcopy(self.data);data['ports'].pop(next(iter(data['ports'])))
        with self.assertRaisesRegex(ValueError,'every stable'):validate(data,self.catalog)

    def test_reject_copied_translation(self):
        for language in ['Tr','En']:
            data=copy.deepcopy(self.data);a,b=list(data['ports'])[:2]
            data['ports'][b]['description'+language]=data['ports'][a]['description'+language]
            with self.assertRaisesRegex(ValueError,'duplicate'):validate(data,self.catalog)

    def test_reject_unknown_provenance(self):
        data=copy.deepcopy(self.data);data['ports'][next(iter(data['ports']))]['sources']=['missing']
        with self.assertRaisesRegex(ValueError,'provenance'):validate(data,self.catalog)

    def test_statistics_need_year(self):
        data=copy.deepcopy(self.data);data['ports'][next(iter(data['ports']))]['statistics']={'tonnes':100}
        with self.assertRaisesRegex(ValueError,'source year'):validate(data,self.catalog)

    def test_country_correction_is_bilingual(self):
        data=copy.deepcopy(self.data);data['ports']['wpi-47340'].pop('countryEn')
        with self.assertRaisesRegex(ValueError,'both languages'):validate(data,self.catalog)

    def test_reject_invalid_source_url_and_one_language_fact(self):
        data=copy.deepcopy(self.data);data['sources'][next(iter(data['sources']))]['url']='javascript:alert(1)'
        with self.assertRaisesRegex(ValueError,'HTTPS'):validate(data,self.catalog)
        data=copy.deepcopy(self.data);data['ports'][next(iter(data['ports']))]['facts']=[{'tr':'Bir bilgi'}]
        with self.assertRaisesRegex(ValueError,'both languages'):validate(data,self.catalog)


if __name__=='__main__':unittest.main()
