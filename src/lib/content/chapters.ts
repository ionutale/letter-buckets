import de from '../../../messages/de.json';
import en from '../../../messages/en.json';
import it from '../../../messages/it.json';
import ro from '../../../messages/ro.json';
import ru from '../../../messages/ru.json';
import { type Locale, type PackageId } from './schema.js';

/**
 * The five chapter names of each world, in level order (levels 1–10, 11–20, …).
 * Package 1 reuses the UI labels verbatim so the native export and the web
 * chapter tabs always agree. Packages 2 and 3 are the native-only names.
 */
export const PACKAGE_IDS: readonly PackageId[] = ['p1', 'p2', 'p3'];

export const CHAPTER_NAMES: Record<PackageId, Record<Locale, string[]>> = {
	p1: {
		ro: [ro.chapter_home, ro.chapter_farm, ro.chapter_town, ro.chapter_nature, ro.chapter_world],
		it: [it.chapter_home, it.chapter_farm, it.chapter_town, it.chapter_nature, it.chapter_world],
		en: [en.chapter_home, en.chapter_farm, en.chapter_town, en.chapter_nature, en.chapter_world],
		de: [de.chapter_home, de.chapter_farm, de.chapter_town, de.chapter_nature, de.chapter_world],
		ru: [ru.chapter_home, ru.chapter_farm, ru.chapter_town, ru.chapter_nature, ru.chapter_world]
	},
	p2: {
		ro: ['În jurul casei', 'În oraș', 'Mașini', 'Locuri sălbatice', 'Basme'],
		it: ['Intorno alla casa', 'In città', 'Macchine', 'Luoghi selvaggi', 'Fiabe'],
		en: ['Around the house', 'In the city', 'Machines', 'Wild places', 'Fairy tales'],
		de: ['Rund ums Haus', 'In der Stadt', 'Maschinen', 'Wilde Orte', 'Märchen'],
		ru: ['Вокруг дома', 'В городе', 'Машины', 'Дикие места', 'Сказки']
	},
	p3: {
		ro: ['Eu și ceilalți', 'La masă', 'Sărbători', 'Cer și pământ', 'Povești și eroi'],
		it: ['Io e gli altri', 'A tavola', 'Feste', 'Cielo e terra', 'Storie ed eroi'],
		en: ['Me and others', 'At the table', 'Festivals', 'Sky and earth', 'Stories and heroes'],
		de: ['Ich und die anderen', 'Am Tisch', 'Feste', 'Himmel und Erde', 'Geschichten und Helden'],
		ru: ['Я и другие', 'За столом', 'Праздники', 'Небо и земля', 'Истории и герои']
	}
};
