"""Content contract regressions: reject incomplete, copied or unsourced entries."""
import copy
import json
import hashlib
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

    def test_editorial_review_matches_every_current_record_and_source(self):
        ledger=json.loads((CONTENT/'harbor_information_review.json').read_text(encoding='utf8'))
        self.assertEqual(set(ledger['ports']),set(self.data['ports']))
        for id,entry in self.data['ports'].items():
            review=ledger['ports'][id]
            self.assertEqual(review['status'],'reviewed',id)
            self.assertEqual(review['languages'],['tr','en'],id)
            self.assertGreater(len(review['evidence']),60,id)
            digest=hashlib.sha256(json.dumps(entry,ensure_ascii=False,sort_keys=True).encode()).hexdigest()
            self.assertEqual(review['contentSha256'],digest,id)
            self.assertEqual(review['sourceIds'],entry['sources'],id)
            self.assertEqual(review['sourceReferences'],[dict(id=sid,**self.data['sources'][sid]) for sid in entry['sources']],id)

    def test_editorial_facts_require_bilingual_content(self):
        data=copy.deepcopy(self.data)
        data['ports']['wpi-44380']['didYouKnow']={'tr':'Bir bilgi'}
        with self.assertRaisesRegex(ValueError,'both languages'):validate(data,self.catalog)
        self.assertIn('didYouKnow: JourneyText',render(self.data,self.catalog))

    def test_reject_partial_coverage(self):
        data=copy.deepcopy(self.data);data['ports'].pop(next(iter(data['ports'])))
        with self.assertRaisesRegex(ValueError,'every stable'):validate(data,self.catalog)

    def test_every_story_requires_a_bilingual_title_and_body(self):
        first=next(iter(self.data['ports']))
        data=copy.deepcopy(self.data);data['ports'][first].pop('didYouKnow')
        with self.assertRaises(ValueError):validate(data,self.catalog)
        for field in ['titleTr','titleEn','tr','en']:
            data=copy.deepcopy(self.data);data['ports'][first]['didYouKnow'].pop(field)
            with self.assertRaises(ValueError):validate(data,self.catalog)

    def test_reject_copied_editorial_title_or_body(self):
        a,b=list(self.data['ports'])[:2]
        for field in ['titleTr','titleEn','tr','en']:
            data=copy.deepcopy(self.data)
            data['ports'][b]['didYouKnow'][field]='  '+data['ports'][a]['didYouKnow'][field].upper()+'  '
            with self.assertRaisesRegex(ValueError,'Duplicate editorial'):validate(data,self.catalog)

    def test_reject_unknown_schema_and_invalid_unicode(self):
        data=copy.deepcopy(self.data);data['schema']=99
        with self.assertRaisesRegex(ValueError,'schema'):validate(data,self.catalog)
        data=copy.deepcopy(self.data);data['ports'][next(iter(data['ports']))]['didYouKnow']['tr']+='\ufffd'
        with self.assertRaisesRegex(ValueError,'Unicode'):validate(data,self.catalog)

    def test_unicode_and_dart_string_escaping_are_deterministic(self):
        data=copy.deepcopy(self.data)
        data['ports'][next(iter(data['ports']))]['didYouKnow']['tr']+=' Türkçe "alıntı", $ işareti ve \\ yol.\nYeni satır.'
        output=render(data,self.catalog)
        self.assertEqual(output,render(data,self.catalog))
        self.assertIn('Türkçe \\"alıntı\\"',output)
        self.assertIn('\\$',output)
        self.assertIn('\\nYeni satır.',output)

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
