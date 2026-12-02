package com.budgetbuddy;

import com.budgetbuddy.category.CategoryController;
import com.budgetbuddy.category.dto.CategoryDto;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.category.CategoryService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Example;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.repository.query.FluentQuery;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.util.*;
import java.util.function.Function;

import static org.junit.jupiter.api.Assertions.*;

class CategoryControllerTest {

    private FakeCategoryRepository fakeCategoryRepository;
    private AuthService authService;
    private CategoryService categoryService;
    private CategoryController categoryController;

    @BeforeEach
    void setUp() {
        fakeCategoryRepository = new FakeCategoryRepository();
        var users = org.mockito.Mockito.mock(com.budgetbuddy.auth.UserRepository.class);
        var active = new com.budgetbuddy.auth.UserEntity("Category test", "category@example.test", "hash");
        active.setId(42);
        org.mockito.Mockito.when(users.findById(42)).thenReturn(java.util.Optional.of(active));
        authService = new AuthService(users, null);
        categoryService = new CategoryService(fakeCategoryRepository);
        categoryController = new CategoryController(categoryService, authService);
    }

    @Test
    void testMissingAuthAndUserIdReturns401() {
        ResponseEntity<List<CategoryDto>> response = categoryController.getCategories(null, null);
        assertEquals(HttpStatus.UNAUTHORIZED, response.getStatusCode());
        assertNull(response.getBody());
    }

    @Test
    void testBlankAuthHeaderAndMissingUserIdReturns401() {
        ResponseEntity<List<CategoryDto>> response = categoryController.getCategories("   ", null);
        assertEquals(HttpStatus.UNAUTHORIZED, response.getStatusCode());
    }

    @Test
    void testInvalidTokenReturns401() {
        ResponseEntity<List<CategoryDto>> response = categoryController.getCategories("Bearer invalid_token", null);
        assertEquals(HttpStatus.UNAUTHORIZED, response.getStatusCode());
        assertNull(response.getBody());
    }

    @Test
    void testValidTokenReturnsVisibleCategories() {
        authService.registerToken("valid_token_123", 42);

        CategoryEntity systemCat = new CategoryEntity("Ăn uống", true);
        systemCat.setId(1);

        CategoryEntity userCat = new CategoryEntity(42, "Cà phê & Bánh", true);
        userCat.setId(101);

        fakeCategoryRepository.visibleToUserCategories.put(42, Arrays.asList(systemCat, userCat));

        ResponseEntity<List<CategoryDto>> response = categoryController.getCategories("Bearer valid_token_123", null);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        List<CategoryDto> dtos = response.getBody();
        assertEquals(2, dtos.size());

        CategoryDto dto1 = dtos.get(0);
        assertEquals(1, dto1.getId());
        assertNull(dto1.getUserId());
        assertEquals("Ăn uống", dto1.getName());
        assertTrue(dto1.isActive());

        CategoryDto dto2 = dtos.get(1);
        assertEquals(101, dto2.getId());
        assertEquals(42, dto2.getUserId());
        assertEquals("Cà phê & Bánh", dto2.getName());
        assertTrue(dto2.isActive());
    }

    @Test
    void testUserIdParamCannotAuthenticateWithoutCredentials() {
        CategoryEntity systemCat = new CategoryEntity("Di chuyển", true);
        systemCat.setId(2);

        fakeCategoryRepository.visibleToUserCategories.put(10, List.of(systemCat));

        ResponseEntity<List<CategoryDto>> response = categoryController.getCategories(null, 10);

        assertEquals(HttpStatus.UNAUTHORIZED, response.getStatusCode());
        assertNull(response.getBody());
    }

    static class FakeCategoryRepository implements CategoryRepository {
        final Map<Integer, List<CategoryEntity>> visibleToUserCategories = new HashMap<>();

        @Override
        public List<CategoryEntity> findVisibleToUser(Integer userId) {
            return visibleToUserCategories.getOrDefault(userId, Collections.emptyList());
        }

        @Override public List<CategoryEntity> findByUserIdIsNullAndIsActiveTrue() { return Collections.emptyList(); }
        @Override public List<CategoryEntity> findByUserIdAndIsActiveTrue(Integer userId) { return Collections.emptyList(); }
        @Override public Optional<CategoryEntity> findByUserIdAndName(Integer userId, String name) { return Optional.empty(); }
        @Override public Optional<CategoryEntity> findByUserIdIsNullAndName(String name) { return Optional.empty(); }
        @Override public void flush() {}
        @Override public <S extends CategoryEntity> S saveAndFlush(S entity) { return entity; }
        @Override public <S extends CategoryEntity> List<S> saveAllAndFlush(Iterable<S> entities) { return Collections.emptyList(); }
        @Override public void deleteAllInBatch(Iterable<CategoryEntity> entities) {}
        @Override public void deleteAllByIdInBatch(Iterable<Integer> integers) {}
        @Override public void deleteAllInBatch() {}
        @Override public CategoryEntity getOne(Integer integer) { return null; }
        @Override public CategoryEntity getById(Integer integer) { return null; }
        @Override public CategoryEntity getReferenceById(Integer integer) { return null; }
        @Override public <S extends CategoryEntity> Optional<S> findOne(Example<S> example) { return Optional.empty(); }
        @Override public <S extends CategoryEntity> List<S> findAll(Example<S> example) { return Collections.emptyList(); }
        @Override public <S extends CategoryEntity> List<S> findAll(Example<S> example, Sort sort) { return Collections.emptyList(); }
        @Override public <S extends CategoryEntity> Page<S> findAll(Example<S> example, Pageable pageable) { return Page.empty(); }
        @Override public <S extends CategoryEntity> long count(Example<S> example) { return 0; }
        @Override public <S extends CategoryEntity> boolean exists(Example<S> example) { return false; }
        @Override public <S extends CategoryEntity, R> R findBy(Example<S> example, Function<FluentQuery.FetchableFluentQuery<S>, R> queryFunction) { return null; }
        @Override public <S extends CategoryEntity> S save(S entity) { return entity; }
        @Override public <S extends CategoryEntity> List<S> saveAll(Iterable<S> entities) { return Collections.emptyList(); }
        @Override public Optional<CategoryEntity> findById(Integer integer) { return Optional.empty(); }
        @Override public boolean existsById(Integer integer) { return false; }
        @Override public List<CategoryEntity> findAll() { return Collections.emptyList(); }
        @Override public List<CategoryEntity> findAllById(Iterable<Integer> integers) { return Collections.emptyList(); }
        @Override public long count() { return 0; }
        @Override public void deleteById(Integer integer) {}
        @Override public void delete(CategoryEntity entity) {}
        @Override public void deleteAllById(Iterable<? extends Integer> integers) {}
        @Override public void deleteAll(Iterable<? extends CategoryEntity> entities) {}
        @Override public void deleteAll() {}
        @Override public List<CategoryEntity> findAll(Sort sort) { return Collections.emptyList(); }
        @Override public Page<CategoryEntity> findAll(Pageable pageable) { return Page.empty(); }
    }
}
